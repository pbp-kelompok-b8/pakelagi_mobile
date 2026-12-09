import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';

import 'authentication_fixture.dart';

const _base = 'https://pakelagi.test';

void main() {
  group('ApiSession', () {
    test(
      'respons sesi lama tidak mengubah atau mengembalikan data ke sesi baru',
      () async {
        final pending = Completer<http.Response>();
        final session = authenticatedSession((_) => pending.future);
        await session.login('nina', 'sandi');
        final oldRequest = session.getJson('profiles/me/');
        final result = expectLater(
          oldRequest,
          throwsA(
            isA<ApiException>().having((e) => e.code, 'code', 'stale_session'),
          ),
        );
        await session.login('akun-baru', 'sandi');
        session.updateProfileSummary(
          displayName: 'Akun baru',
          profileComplete: true,
        );
        pending.complete(
          http.Response('{"profile":{"display_name":"Nina"}}', 200),
        );
        await result;
        expect(session.isLoggedIn, isTrue);
        expect(session.displayName, 'Akun baru');
        expect(session.profileComplete, isTrue);
      },
    );

    test(
      'logout lama tidak menghapus sesi yang login saat revokasi berjalan',
      () async {
        final pending = Completer<http.Response>();
        var logins = 0;
        final session = ApiSession(
          baseUrl: _base,
          client: MockClient((request) async {
            if (request.url.path.endsWith('/token/')) {
              logins++;
              return http.Response(
                jsonEncode({
                  'token': 'token-$logins',
                  'account': {'id': logins, 'username': 'akun-$logins'},
                }),
                200,
              );
            }
            return pending.future;
          }),
        );
        await session.login('nina', 'sandi');
        final logout = session.logout();
        await session.login('akun-baru', 'sandi');
        pending.complete(http.Response('', 204));
        expect(await logout, isNull);
        expect(session.isLoggedIn, isTrue);
        expect(session.token, 'token-2');
        expect(session.sessionExpired, isFalse);
      },
    );

    test('login ulang token yang sama tidak mempertahankan token yang sedang dicabut', () async {
      final pending = Completer<http.Response>();
      final session = authenticatedSession((_) => pending.future);
      await session.login('nina', 'sandi');
      final logout = session.logout();
      await session.login('nina', 'sandi');
      pending.complete(http.Response('', 204));
      expect(await logout, isNull);
      expect(session.isLoggedIn, isFalse);
      expect(session.token, isNull);
    });

    for (final status in [401, 403]) {
      test('error $status dari request lama tidak merusak sesi baru', () async {
        final pending = Completer<http.Response>();
        final session = authenticatedSession((_) => pending.future);
        await session.login('nina', 'sandi');
        final result = expectLater(
          session.getJson('profiles/me/'),
          throwsA(isA<ApiException>()),
        );
        await session.login('akun-baru', 'sandi');
        pending.complete(
          http.Response('{"error":{"code":"profile_incomplete"}}', status),
        );
        await result;
        expect(session.isLoggedIn, isTrue);
        expect(session.profileComplete, isTrue);
        expect(session.sessionExpired, isFalse);
      });
    }

    test('instance baru tidak mewarisi token dari sesi lain', () async {
      final session = authenticatedSession(
        (_) async => http.Response('{}', 200),
      );
      await session.login('nina', 'sandi');
      final restarted = ApiSession(baseUrl: _base);
      addTearDown(restarted.dispose);
      expect(restarted.isLoggedIn, isFalse);
      expect(restarted.token, isNull);
      expect(restarted.account, isNull);
    });

    test('logout dengan token dicabut tidak menandai logout sengaja sebagai sesi habis', () async {
      final session = authenticatedSession(
        (_) async => http.Response('{}', 401),
      );
      await session.login('nina', 'sandi');
      await session.logout();
      expect(session.isLoggedIn, isFalse);
      expect(session.sessionExpired, isFalse);
    });

    test('GET membangun URL API dengan parameter berulang', () async {
      late Uri requested;
      final session = ApiSession(
        baseUrl: '$_base/',
        client: MockClient((request) async {
          requested = request.url;
          expect(request.headers['Accept'], 'application/json');
          return http.Response('{"ok": true}', 200);
        }),
      );

      final data = await session.getJson(
        'listings/',
        query: {
          'q': 'kemeja',
          'size': ['M', 'L'],
        },
      );

      expect(data, {'ok': true});
      expect(requested.path, '/api/v1/listings/');
      expect(requested.queryParametersAll['size'], ['M', 'L']);
      expect(requested.queryParameters['q'], 'kemeja');
    });

    test('login token dan logout mengirim revokasi terautentikasi', () async {
      final calls = <http.Request>[];
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient((request) async {
          calls.add(request);
          if (request.url.path == '/api/v1/auth/token/') {
            return http.Response(
              jsonEncode({
                'token': 'real-token',
                'account': {'id': 7, 'username': 'nina', 'email': 'n@x.id'},
                'profile_complete': true,
              }),
              200,
            );
          }
          return http.Response('', 204);
        }),
      );
      final account = await session.login(' nina ', 'rahasia');
      expect(account.username, 'nina');
      expect(session.canManageListings, isTrue);
      expect(session.token, 'real-token');
      expect(calls, hasLength(1));
      expect(calls.single.method, 'POST');
      expect(calls.single.headers['Authorization'], isNull);
      expect(calls.single.headers['Cookie'], isNull);
      expect(calls.single.headers['X-CSRFToken'], isNull);
      expect(jsonDecode(calls.single.body), {
        'username': 'nina',
        'password': 'rahasia',
      });
      await session.getJson('listings/');
      expect(calls.last.headers['Authorization'], 'Token real-token');
      await session.sendJson('PATCH', 'profiles/me/', body: {'name': 'Nina'});
      expect(calls.last.headers['Authorization'], 'Token real-token');
      await session.logout();
      expect(calls.last.url.path, '/api/v1/auth/logout/');
      expect(calls.last.method, 'POST');
      expect(calls.last.headers['Authorization'], 'Token real-token');
      expect(session.isLoggedIn, isFalse);
      expect(session.token, isNull);
      await session.getJson('listings/');
      expect(calls.last.headers['Authorization'], isNull);
    });

    test(
      'registrasi menyimpan sesi belum Member dan tujuan onboarding',
      () async {
        final calls = <http.Request>[];
        final session = ApiSession(
          baseUrl: _base,
          client: MockClient((request) async {
            calls.add(request);
            return http.Response(
              jsonEncode({
                'token': 'test-token',
                'account': {'id': 42, 'username': 'nina'},
                'profile_complete': false,
                'next': '/api/v1/profiles/',
              }),
              201,
            );
          }),
        );
        var notifications = 0;
        session.addListener(() => notifications++);

        final account = await session.register(' nina ', ' sandi ', ' sandi ');

        expect(account.username, 'nina');
        expect(account.email, '');
        expect(session.isLoggedIn, isTrue);
        expect(session.canManageListings, isFalse);
        expect(session.profileComplete, isFalse);
        expect(session.isModerator, isFalse);
        expect(session.next, '/api/v1/profiles/');
        expect(session.token, 'test-token');
        expect(notifications, 1);
        expect(calls.last.method, 'POST');
        expect(calls.last.url.path, '/api/v1/auth/register/');
        expect(calls.last.headers['Authorization'], isNull);
        expect(calls.last.headers['X-CSRFToken'], isNull);
        expect(calls.last.headers['Referer'], isNull);
        expect(jsonDecode(calls.last.body), {
          'username': 'nina',
          'password': ' sandi ',
          'password_confirmation': ' sandi ',
        });
      },
    );

    test(
      'login membaca flag opsional dan hanya menerima next API lokal',
      () async {
        var complete = true;
        String? next = '/api/v1/profiles/me/';
        final session = ApiSession(
          baseUrl: _base,
          client: MockClient((request) async {
            return http.Response(
              jsonEncode({
                'token': 'test-token',
                'account': {'id': 7, 'username': 'nina'},
                'profile_complete': complete,
                'next': next,
                if (complete) 'is_moderator': true,
              }),
              200,
            );
          }),
        );

        await session.login('nina', 'sandi');
        expect(session.profileComplete, isTrue);
        expect(session.isModerator, isTrue);
        expect(session.next, '/api/v1/profiles/me/');
        session.updateProfileSummary(displayName: 'Nama sesi lama');
        complete = false;
        next = 'https://evil.test/api/v1/profiles/';
        await session.login('nina', 'sandi');
        expect(session.isModerator, isFalse);
        expect(session.displayName, isEmpty);
        expect(session.canManageListings, isFalse);
        expect(session.next, isNull);
        next = '/api/v1/profiles/';
        await session.login('nina', 'sandi');
        expect(session.next, '/api/v1/profiles/');
      },
    );

    test(
      'logout gagal tetap membersihkan seluruh state dan memberi error aman',
      () async {
        final session = authenticatedSession(
          (_) async => throw http.ClientException('rahasia'),
        );
        await session.login('nina', 'sandi');
        session.updateProfileSummary(displayName: 'Nina');
        expect(await session.logout(), isA<ApiException>());
        expect(session.account, isNull);
        expect(session.profileComplete, isFalse);
        expect(session.isModerator, isFalse);
        expect(session.displayName, isEmpty);
        expect(session.next, isNull);
        expect(session.token, isNull);
      },
    );

    test(
      '401 menghapus sesi, bukan 403 izin atau profile_incomplete',
      () async {
        var status = 403;
        var code = 'permission_denied';
        final session = authenticatedSession(
          (_) async => http.Response(
            jsonEncode({
              'error': {'code': code, 'message': 'Tidak diizinkan.'},
            }),
            status,
          ),
        );
        await session.login('nina', 'sandi');
        session.updateProfileSummary(displayName: 'Nina');
        await expectLater(
          session.getJson('private/'),
          throwsA(isA<ApiException>()),
        );
        expect(session.isLoggedIn, isTrue);
        code = 'profile_incomplete';
        await expectLater(
          session.getJson('private/'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.isProfileIncomplete,
              'profil belum lengkap',
              isTrue,
            ),
          ),
        );
        expect(session.isLoggedIn, isTrue);
        expect(session.profileComplete, isFalse);
        status = 401;
        code = 'not_authenticated';
        await expectLater(
          session.getJson('private/'),
          throwsA(isA<ApiException>()),
        );
        expect(session.isLoggedIn, isFalse);
        expect(session.token, isNull);
        expect(session.profileComplete, isFalse);
        expect(session.isModerator, isFalse);
        expect(session.displayName, isEmpty);
        expect(session.next, isNull);
      },
    );

    for (final token in [null, '', '   ', 42]) {
      test('login/register menolak token tidak valid: $token', () async {
        final session = ApiSession(
          baseUrl: _base,
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'token': token,
                'account': {'id': 1, 'username': 'nina'},
              }),
              200,
            ),
          ),
        );
        var notifications = 0;
        session.addListener(() => notifications++);
        await expectLater(
          session.login('nina', 'sandi'),
          throwsA(isA<ApiException>()),
        );
        await expectLater(
          session.register('nina', 'sandi', 'sandi'),
          throwsA(isA<ApiException>()),
        );
        expect(session.isLoggedIn, isFalse);
        expect(session.token, isNull);
        expect(notifications, 0);
      });
    }

    test('login 401 memakai pesan generik tanpa detail kredensial', () async {
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient((request) async {
          return http.Response(
            '{"error":{"code":"invalid_credentials","message":"username tidak ada"}}',
            401,
          );
        }),
      );
      await expectLater(
        session.login('nina', 'sandi'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'pesan generik',
            'Username atau kata sandi belum cocok. Coba lagi.',
          ),
        ),
      );
      expect(session.isLoggedIn, isFalse);
    });

    test(
      'error registrasi mempertahankan field dan tidak membuat sesi',
      () async {
        var status = 400;
        final session = ApiSession(
          baseUrl: _base,
          client: MockClient((request) async {
            return http.Response(
              jsonEncode({
                'error': {
                  'code': 'validation_error',
                  'message': 'detail database internal',
                  'fields': {
                    'username': ['Username sudah dipakai.'],
                  },
                },
              }),
              status,
            );
          }),
        );
        await expectLater(
          session.register('nina', 'sandi', 'sandi'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.fieldError('username'),
              'username',
              'Username sudah dipakai.',
            ),
          ),
        );
        expect(session.isLoggedIn, isFalse);
        status = 500;
        await expectLater(
          session.register('nina', 'sandi', 'sandi'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'pesan aman',
              'Server sedang bermasalah. Coba lagi nanti.',
            ),
          ),
        );
        expect(session.isLoggedIn, isFalse);
      },
    );

    test('timeout autentikasi tidak membuat akun lokal', () async {
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient((_) async {
          throw TimeoutException('detail jaringan');
        }),
      );
      await expectLater(
        session.register('nina', 'sandi', 'sandi'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isNetworkError, 'network', isTrue)
              .having(
                (e) => e.message,
                'aman',
                'Server terlalu lama merespons. Coba lagi sebentar lagi.',
              ),
        ),
      );
      expect(session.isLoggedIn, isFalse);
      expect(session.token, isNull);
    });

    test(
      'URL eksternal tetap dibangun dari base dan redirect tidak diikuti',
      () async {
        final requests = <http.Request>[];
        final session = authenticatedSession((request) async {
          requests.add(request);
          expect(request.url.origin, _base);
          expect(request.followRedirects, isFalse);
          return http.Response(
            '',
            302,
            headers: {'location': 'https://evil.test/'},
          );
        });
        await session.login('nina', 'sandi');
        await expectLater(
          session.getJson('https://evil.test/private'),
          throwsA(isA<ApiException>()),
        );
        expect(requests, hasLength(1));
      },
    );

    test('login 401 tidak menghapus sesi aktif atau memberi notifikasi kedaluwarsa', () async {
      var invalid = false;
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient(
          (_) async => invalid
              ? http.Response('{"detail":"Invalid credentials"}', 401)
              : http.Response(
                  '{"token":"valid-token","account":{"id":1,"username":"nina"}}',
                  200,
                ),
        ),
      );
      await session.login('nina', 'sandi');
      invalid = true;
      var notifications = 0;
      session.addListener(() => notifications++);
      await expectLater(
        session.login('nina', 'wrong'),
        throwsA(isA<ApiException>()),
      );
      expect(session.isLoggedIn, isTrue);
      expect(session.token, 'valid-token');
      expect(session.sessionExpired, isFalse);
      expect(notifications, 0);
    });

    test('error validasi DRF menjadi ApiException per field', () async {
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'title': ['Minimal 5 karakter.'],
              'non_field_errors': ['Data belum lengkap.'],
            }),
            400,
          ),
        ),
      );

      await expectLater(
        session.getJson('listings/'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'Data belum lengkap.')
              .having(
                (e) => e.fieldError('title'),
                'title',
                'Minimal 5 karakter.',
              ),
        ),
      );
    });

    test('403 sesi tidak valid menampilkan pesan masuk ulang', () async {
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient(
          (_) async => http.Response(
            '{"detail": "Authentication credentials were not provided."}',
            403,
          ),
        ),
      );

      await expectLater(
        session.getJson('listings/mine/'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('masuk kembali'),
          ),
        ),
      );
    });

    test('kegagalan jaringan menjadi ApiException tanpa status', () async {
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient((_) async => throw http.ClientException('offline')),
      );

      await expectLater(
        session.getJson('listings/'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isNetworkError,
            'isNetworkError',
            isTrue,
          ),
        ),
      );
    });

    test('403 sesi habis tidak dianggap profil belum lengkap', () {
      ApiException from403(String detail) => ApiException.fromResponse(
        http.Response(jsonEncode({'detail': detail}), 403),
      );

      final expired = from403('Authentication credentials were not provided.');
      expect(expired.isProfileIncomplete, isFalse);

      final incomplete = from403('Lengkapi profil untuk mengakses favorit.');
      expect(incomplete.isProfileIncomplete, isTrue);
    });
  });
}
