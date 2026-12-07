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

    test(
      'login mengambil CSRF, menyimpan sesi, lalu logout membersihkan',
      () async {
        final calls = <http.Request>[];
        final session = ApiSession(
          baseUrl: _base,
          client: MockClient((request) async {
            calls.add(request);
            if (request.url.path == '/accounts/login/') {
              return http.Response(
                '<html></html>',
                200,
                headers: {
                  'set-cookie': 'csrftoken=awal; expires=Thu, 25 Nov 2027 10:00:00 GMT; Path=/',
                },
              );
            }
            if (request.url.path == '/api/v1/accounts/login/') {
              return http.Response(
                jsonEncode({
                  'account': {'id': 7, 'username': 'nina', 'email': 'n@x.id'},
                  'profile_complete': true,
                }),
                200,
                headers: {
                  'set-cookie':
                      'csrftoken=baru; expires=Thu, 25 Nov 2027 10:00:00 GMT; Path=/,'
                      'sessionid=abc; HttpOnly; Path=/',
                },
              );
            }
            return http.Response('', 204);
          }),
        );

        final account = await session.login('nina', 'rahasia');

        expect(account.username, 'nina');
        expect(session.canManageListings, isTrue);
        expect(session.cookies, {'csrftoken': 'baru', 'sessionid': 'abc'});
        final loginCall = calls[1];
        expect(loginCall.headers['X-CSRFToken'], 'awal');
        expect(loginCall.headers['Referer'], '$_base/');
        expect(loginCall.headers['Cookie'], 'csrftoken=awal');
        expect(jsonDecode(loginCall.body), {
          'username': 'nina',
          'password': 'rahasia',
        });

        await session.logout();
        expect(calls.last.headers['X-CSRFToken'], 'baru');
        expect(session.isLoggedIn, isFalse);
        expect(session.cookies, isEmpty);
      },
    );

    test(
      'registrasi menyimpan sesi belum Member dan tujuan onboarding',
      () async {
        final calls = <http.Request>[];
        final session = ApiSession(
          baseUrl: _base,
          client: MockClient((request) async {
            calls.add(request);
            if (request.url.path == '/accounts/login/') {
              return http.Response(
                '',
                200,
                headers: {'set-cookie': 'csrftoken=awal'},
              );
            }
            return http.Response(
              jsonEncode({
                'account': {'id': 42, 'username': 'nina'},
                'profile_complete': false,
                'next': '/api/v1/profiles/',
              }),
              201,
              headers: {'set-cookie': 'sessionid=baru, csrftoken=rotasi'},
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
        expect(session.cookies, {'sessionid': 'baru', 'csrftoken': 'rotasi'});
        expect(notifications, 1);
        expect(calls.last.method, 'POST');
        expect(calls.last.url.path, '/api/v1/accounts/register/');
        expect(calls.last.headers['X-CSRFToken'], 'awal');
        expect(calls.last.headers['Referer'], '$_base/');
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
            if (request.url.path == '/accounts/login/') {
              return http.Response(
                '',
                200,
                headers: {'set-cookie': 'csrftoken=awal'},
              );
            }
            return http.Response(
              jsonEncode({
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
        expect(session.cookies, isEmpty);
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
        expect(session.cookies, isEmpty);
        expect(session.profileComplete, isFalse);
        expect(session.isModerator, isFalse);
        expect(session.displayName, isEmpty);
        expect(session.next, isNull);
      },
    );

    test('CSRF gagal diperbarui tanpa mengulang POST', () async {
      var posts = 0;
      var csrfGets = 0;
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient((request) async {
          if (request.method == 'GET') {
            csrfGets++;
            return http.Response(
              '',
              200,
              headers: {'set-cookie': 'csrftoken=token$csrfGets'},
            );
          }
          posts++;
          return http.Response(
            '{"error":{"code":"csrf_failed","message":"CSRF Failed"}}',
            403,
          );
        }),
      );
      await expectLater(
        session.login('nina', 'sandi'),
        throwsA(isA<ApiException>()),
      );
      expect(posts, 1);
      expect(csrfGets, 2);
      expect(session.cookies['csrftoken'], 'token2');
      expect(session.isLoggedIn, isFalse);
    });

    test('login 401 memakai pesan generik tanpa detail kredensial', () async {
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient((request) async {
          if (request.method == 'GET') {
            return http.Response(
              '',
              200,
              headers: {'set-cookie': 'csrftoken=awal'},
            );
          }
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
            if (request.method == 'GET') {
              return http.Response(
                '',
                200,
                headers: {'set-cookie': 'csrftoken=awal'},
              );
            }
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
      expect(session.cookies, isEmpty);
    });

    test('cookie yang dihapus server ikut dihapus', () async {
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient(
          (request) async => http.Response(
            '{}',
            200,
            headers: {
              'set-cookie': request.url.queryParameters.containsKey('hapus')
                  ? 'sessionid=""; expires=Thu, 01 Jan 1970 00:00:00 GMT; Max-Age=0; Path=/'
                  : 'sessionid=abc; Path=/',
            },
          ),
        ),
      );

      await session.getJson('x/');
      expect(session.cookies['sessionid'], 'abc');
      await session.getJson('x/', query: {'hapus': '1'});
      expect(session.cookies.containsKey('sessionid'), isFalse);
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

    test('403 berbahasa Inggris diganti pesan yang jelas', () async {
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
            contains('Masuk'),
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
