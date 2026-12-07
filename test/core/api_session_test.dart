import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';

const _base = 'https://pakelagi.test';

void main() {
  group('ApiSession', () {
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

    test('upload multipart mengirim file, CSRF, dan progres', () async {
      late http.Request upload;
      final session = ApiSession(
        baseUrl: _base,
        client: MockClient((request) async {
          if (request.url.path == '/accounts/login/') {
            return http.Response(
              '',
              200,
              headers: {'set-cookie': 'csrftoken=tok; Path=/'},
            );
          }
          upload = request;
          return http.Response('{"id": "abc", "url": "https://x/abc/"}', 201);
        }),
      );
      final progress = <double>[];

      final data = await session.sendMultipart(
        'listings/photos/',
        field: 'image',
        bytes: List<int>.filled(2048, 7),
        filename: 'foto.jpg',
        onProgress: progress.add,
      );

      expect(data, {'id': 'abc', 'url': 'https://x/abc/'});
      expect(upload.url.path, '/api/v1/listings/photos/');
      expect(upload.headers['X-CSRFToken'], 'tok');
      expect(upload.headers['content-type'], startsWith('multipart/form-data'));
      expect(
        utf8.decode(upload.bodyBytes, allowMalformed: true),
        contains('name="image"; filename="foto.jpg"'),
      );
      expect(progress, isNotEmpty);
      expect(progress.last, 1.0);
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
