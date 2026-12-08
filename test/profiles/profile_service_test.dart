import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/models/profile.dart';
import 'package:pakelagi_mobile/profiles/services/profile_service.dart';

Map<String, dynamic> response({String name = 'Nina', bool moderator = true}) =>
    {
      'profile': {
        'user_id': 42,
        'display_name': name,
        'contact_type': 'instagram',
        'contact_value': 'nina',
        'phone_number': '+628123456789',
      },
      'account': {
        'username': 'nina',
        'email': 'privat@example.com',
        'is_moderator': moderator,
      },
    };

void main() {
  test(
    'kontak publik tertunda tidak dikembalikan setelah sesi berubah',
    () async {
      final pending = Completer<http.Response>();
      final session = ApiSession(client: MockClient((_) => pending.future));
      final result = ProfileService(session).fetchPublic(42);
      final assertion = expectLater(result, throwsA(isA<ApiException>()));
      session.markSessionExpired();
      pending.complete(
        http.Response(
          jsonEncode({
            'profile': {'user_id': 42, 'display_name': 'Nina'},
            'contact': {'type': 'email', 'value': 'privat@example.com'},
          }),
          200,
        ),
      );
      await assertion;
    },
  );

  test('respons akun lama ditolak setelah login akun berbeda', () async {
    final pending = Completer<http.Response>();
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/auth/token/')) {
          final username = (jsonDecode(r.body) as Map)['username'];
          return http.Response(
            jsonEncode({
              'token': username,
              'account': {
                'id': username == 'awal' ? 42 : 99,
                'username': username,
              },
              'profile_complete': false,
            }),
            200,
          );
        }
        return pending.future;
      }),
    );
    await session.login('awal', 'sandi');
    final result = ProfileService(session).fetchOwn();
    final assertion = expectLater(
      result,
      throwsA(
        isA<ApiException>().having((e) => e.code, 'kode', 'stale_session'),
      ),
    );
    await session.login('baru', 'sandi');
    pending.complete(http.Response(jsonEncode(response()), 200));
    await assertion;
    expect(session.account!.username, 'baru');
    expect(session.displayName, isEmpty);
    expect(session.isModerator, isFalse);
  });

  test(
    'flag moderator yang tidak dikirim tidak menimpa ringkasan autentikasi',
    () async {
      final payload = response();
      (payload['account'] as Map).remove('is_moderator');
      final session = ApiSession(
        client: MockClient(
          (_) async => http.Response(jsonEncode(payload), 200),
        ),
      );
      session.updateProfileSummary(displayName: 'Lama', isModerator: true);
      await ProfileService(session).fetchOwn();
      expect(session.isModerator, isTrue);
    },
  );

  test(
    'respons privat tertunda setelah logout ditolak tanpa memulihkan ringkasan',
    () async {
      final pending = Completer<http.Response>();
      final session = ApiSession(client: MockClient((_) => pending.future));
      final result = ProfileService(session).fetchOwn();
      final assertion = expectLater(result, throwsA(isA<ApiException>()));
      session.markSessionExpired();
      pending.complete(http.Response(jsonEncode(response()), 200));
      await assertion;
      expect(session.displayName, isEmpty);
      expect(session.isModerator, isFalse);
      expect(session.profileComplete, isFalse);
    },
  );

  for (final status in [400, 401, 403, 404, 409, 500]) {
    test(
      'error profil $status aman dan tidak menerapkan input spekulatif',
      () async {
        final session = ApiSession(
          client: MockClient(
            (r) async => http.Response(
              jsonEncode({
                'error': {
                  'code': status == 403
                      ? 'profile_incomplete'
                      : 'validation_error',
                  'message': 'detail internal',
                  'fields': {
                    'display_name': ['Nama wajib.'],
                  },
                },
              }),
              status,
            ),
          ),
        );
        session.updateProfileSummary(displayName: 'Lama');
        await expectLater(
          ProfileService(session)
              .onboard(const ProfileInput(displayName: 'Baru')),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'status', status)
                .having(
                  (e) => e.isProfileIncomplete,
                  'incomplete',
                  status == 403,
                ),
          ),
        );
        expect(session.displayName, status == 401 ? '' : 'Lama');
        expect(session.profileComplete, isFalse);
      },
    );
  }
  for (final failure in [
    http.ClientException('rahasia'),
    TimeoutException('rahasia'),
  ]) {
    test(
      'kegagalan transport profil menjadi error jaringan aman ${failure.runtimeType}',
      () async {
        final session = ApiSession(
          client: MockClient((_) async => throw failure),
        );
        await expectLater(
          ProfileService(session).fetchOwn(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.isNetworkError, 'network', isTrue)
                .having((e) => e.message.contains('rahasia'), 'aman', isFalse),
          ),
        );
      },
    );
  }
  test(
    'respons malformed tidak mengubah ringkasan dan menghasilkan error aman',
    () async {
      final session = ApiSession(
        client: MockClient(
          (_) async => http.Response('{"profile":{},"account":{}}', 200),
        ),
      );
      session.updateProfileSummary(displayName: 'Lama');
      await expectLater(
        ProfileService(session).fetchOwn(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isNetworkError,
            'bukan jaringan',
            isFalse,
          ),
        ),
      );
      expect(session.displayName, 'Lama');
    },
  );

  test(
    'publik tidak mengubah ringkasan sesi atau menyimpan kontak response lama',
    () async {
      var contact = true;
      final session = ApiSession(
        client: MockClient((r) async {
          expect(r.url.path, '/api/v1/profiles/42/');
          return http.Response(
            jsonEncode({
              'profile': {'user_id': 42, 'display_name': 'Penjual'},
              'contact': contact
                  ? {'type': 'email', 'value': 'kontak@example.com'}
                  : null,
            }),
            200,
          );
        }),
      );
      session.updateProfileSummary(displayName: 'Pemilik');
      final service = ProfileService(session);
      expect(
        (await service.fetchPublic(42)).contact!.value,
        'kontak@example.com',
      );
      session.markSessionExpired();
      contact = false;
      expect((await service.fetchPublic(42)).contact, isNull);
      expect(session.displayName, isEmpty);
    },
  );

  test(
    'PATCH gagal tidak menerapkan sebagian nama, email, atau kontak',
    () async {
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.method == 'PATCH') {
            expect(jsonDecode(r.body), {
              'display_name': 'Baru',
              'contact_value': 'baru',
              'email': 'baru@example.com',
            });
            return http.Response(
              jsonEncode({
                'error': {
                  'code': 'validation_error',
                  'fields': {
                    'email': ['Email tidak valid.'],
                  },
                },
              }),
              400,
            );
          }
          return http.Response(jsonEncode(response()), 200);
        }),
      );
      final service = ProfileService(session);
      final own = await service.fetchOwn();
      await expectLater(
        service.update(
          own,
          const ProfileInput(
            displayName: 'Baru',
            contactType: 'instagram',
            contactValue: 'baru',
            phoneNumber: '+628123456789',
            email: 'baru@example.com',
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 400)
              .having((e) => e.code, 'kode', 'validation_error'),
        ),
      );
      expect(session.displayName, 'Nina');
      expect(session.profileComplete, isTrue);
      expect(session.isModerator, isTrue);
      expect(own.account.email, 'privat@example.com');
      expect(own.contactValue, 'nina');
      expect((await service.fetchOwn()).account.email, 'privat@example.com');
    },
  );

  for (final payload in [
    {'profile': <String, dynamic>{}, 'contact': null},
    {
      'profile': {'user_id': 42, 'display_name': 'Nina'},
      'contact': {'value': 123},
    },
  ]) {
    test('respons publik malformed aman: $payload', () async {
      final session = ApiSession(
        client: MockClient(
          (_) async => http.Response(jsonEncode(payload), 200),
        ),
      );
      session.updateProfileSummary(displayName: 'Pemilik');
      await expectLater(
        ProfileService(session).fetchPublic(42),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'kode', 'invalid_response')
              .having(
                (e) => e.message,
                'pesan aman',
                'Respons profil dari server tidak valid.',
              ),
        ),
      );
      expect(session.displayName, 'Pemilik');
    });
  }

  test(
    'remove avatar dan cover hanya PATCH profil, bukan hapus akun',
    () async {
      final calls = <http.Request>[];
      final session = ApiSession(
        client: MockClient((r) async {
          calls.add(r);
          if (r.url.path.endsWith('/auth/token/')) {
            return http.Response(
              '{"token":"abc","account":{"id":42,"username":"nina","email":"privat@example.com"},"profile_complete":true}',
              200,
            );
          }
          return http.Response(jsonEncode(response()), 200);
        }),
      );
      await session.login('nina', 'sandi');
      final service = ProfileService(session);
      final own = await service.fetchOwn();
      calls.clear();
      await service.update(
        own,
        ProfileInput.fromProfile(own),
        removeAvatar: true,
        removeCover: true,
      );
      expect(calls, hasLength(1));
      expect(calls.single.method, 'PATCH');
      expect(calls.single.url.path, '/api/v1/profiles/me/');
      expect(jsonDecode(calls.single.body), {
        'remove_avatar': true,
        'remove_cover': true,
      });
      expect(session.isLoggedIn, isTrue);
      expect(session.token, 'abc');
      expect(session.account!.id, 42);
      expect(session.account!.email, 'privat@example.com');
    },
  );

  test('baca sendiri dan PATCH hanya field berubah, tanpa ID target', () async {
    final calls = <http.Request>[];
    final session = ApiSession(
      client: MockClient((r) async {
        calls.add(r);
        return http.Response(jsonEncode(response(moderator: false)), 200);
      }),
    );
    final service = ProfileService(session);
    final own = await service.fetchOwn();
    expect(calls.last.method, 'GET');
    expect(calls.last.url.path, '/api/v1/profiles/me/');
    await service.update(
      own,
      const ProfileInput(
        displayName: 'Nina',
        bio: 'Baru',
        contactType: 'instagram',
        contactValue: 'nina',
        phoneNumber: '+628123456789',
        email: 'privat@example.com',
      ),
      removeCover: true,
    );
    expect(calls.last.method, 'PATCH');
    expect(calls.last.url.path, '/api/v1/profiles/me/');
    expect(jsonDecode(calls.last.body), {'bio': 'Baru', 'remove_cover': true});
    expect(session.isModerator, isFalse);
  });

  test(
    'onboarding memakai sesi yang sama dan ringkasan berasal dari server',
    () async {
      late http.Request sent;
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/token/')) {
            return http.Response(
              '{"token":"abc","account":{"id":42,"username":"nina"},"profile_complete":false}',
              200,
            );
          }
          sent = r;
          return http.Response(jsonEncode(response()), 201);
        }),
      );
      await session.login('nina', 'sandi');
      final service = ProfileService(session);
      final own = await service.onboard(
        const ProfileInput(displayName: ' Nina lokal '),
      );
      expect(sent.method, 'POST');
      expect(sent.url.path, '/api/v1/profiles/');
      expect(sent.headers['Authorization'], 'Token abc');
      expect(jsonDecode(sent.body), {
        'display_name': 'Nina lokal',
        'bio': '',
        'city': '',
        'avatar_url': '',
        'cover_url': '',
        'phone_number': '',
        'contact_type': '',
        'contact_value': '',
        'email': '',
      });
      expect(own.account.email, 'privat@example.com');
      expect(session.displayName, 'Nina');
      expect(session.profileComplete, isTrue);
      expect(session.isModerator, isTrue);
    },
  );
}
