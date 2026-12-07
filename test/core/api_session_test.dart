import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';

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
