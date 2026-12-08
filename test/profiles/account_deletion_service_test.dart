import 'dart:async';
import 'dart:convert';

import 'package:pakelagi_mobile/core/api_session.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/profiles/services/account_deletion_service.dart';

void main() {
  test(
    '400 username dan password salah menghasilkan error generik identik',
    () async {
      for (final body in [
        '{"username":["Username tidak cocok"]}',
        '{"password":["Password salah"]}',
        '<html>secret</html>',
      ]) {
        final client = MockClient((_) async => http.Response(body, 400));
        addTearDown(client.close);
        final service = AccountDeletionService(
          client: client,
          baseUrl: 'https://api.example.test/',
        );
        await expectLater(
          service.deleteAccount(
            username: 'nina',
            password: 'secret',
            sessionId: 'session',
            csrfToken: 'csrf',
          ),
          throwsA(
            isA<ApiException>()
                .having(
                  (e) => e.message,
                  'pesan generik',
                  'Username atau kata sandi belum cocok. Periksa konfirmasi akun.',
                )
                .having((e) => e.fieldErrors, 'tanpa error per field', isEmpty),
          ),
        );
      }
    },
  );

  test(
    'timeout setelah header respons tidak retry dan tidak mengklaim 204 sukses',
    () async {
      final stream = StreamController<List<int>>();
      var calls = 0;
      final client = MockClient.streaming((_, _) async {
        calls++;
        return http.StreamedResponse(stream.stream, 204);
      });
      addTearDown(client.close);
      final service = AccountDeletionService(
        client: client,
        baseUrl: 'https://api.example.test',
        timeout: const Duration(milliseconds: 10),
      );
      await expectLater(
        service.deleteAccount(
          username: 'nina',
          password: 'secret',
          sessionId: 'session',
          csrfToken: 'csrf',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'hasil tidak pasti',
            'outcome_unknown',
          ),
        ),
      );
      await stream.close();
      expect(calls, 1);
    },
  );

  for (final failure in ['network', 'timeout', 'stream']) {
    test(
      '$failure memiliki outcome tidak pasti tanpa retry atau bocor kredensial',
      () async {
        var calls = 0;
        final client = MockClient.streaming((_, _) async {
          calls++;
          if (failure == 'timeout') {
            return Completer<http.StreamedResponse>().future;
          }
          if (failure == 'network') {
            throw http.ClientException('secret session-value csrf-value');
          }
          return http.StreamedResponse(
            Stream<List<int>>.error(StateError('secret')),
            204,
          );
        });
        final service = AccountDeletionService(
          baseUrl: 'https://api.example.test',
          client: client,
          timeout: const Duration(milliseconds: 10),
        );
        await expectLater(
          service.deleteAccount(
            username: 'nina',
            password: 'secret',
            sessionId: 'session-value',
            csrfToken: 'csrf-value',
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.code, 'code', 'outcome_unknown')
                .having(
                  (e) => e.message,
                  'status aman',
                  contains('Belum dapat memastikan'),
                )
                .having(
                  (e) => e.toString(),
                  'tanpa kredensial',
                  isNot(contains('secret')),
                ),
          ),
        );
        expect(calls, 1);
      },
    );
  }

  for (final baseUrl in [
    'http://api.example.test',
    'https://user:pass@api.example.test',
    'https://api.example.test/path',
    'https://api.example.test?target=1',
    'https://api.example.test#fragment',
  ]) {
    test('menolak origin tidak aman: $baseUrl', () async {
      var calls = 0;
      await expectLater(
        () async {
          final service = AccountDeletionService(
            baseUrl: baseUrl,
            client: MockClient((_) async {
              calls++;
              return http.Response('', 204);
            }),
          );
          await service.deleteAccount(
            username: 'nina',
            password: 'secret',
            sessionId: 'session',
            csrfToken: 'csrf',
          );
        },
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_origin'),
        ),
      );
      expect(calls, 0);
    });
  }

  for (final invalid in [
    '',
    'injected; sessionid=other',
    'line\r\nbreak',
    'with space',
    'comma,value',
    'quote"value',
    'back\\slash',
  ]) {
    for (final csrf in [false, true]) {
      test(
        'menolak cookie/CSRF tidak valid sebelum request: csrf=$csrf ${invalid.length}',
        () async {
          var calls = 0;
          final service = AccountDeletionService(
            baseUrl: 'https://api.example.test',
            client: MockClient((_) async {
              calls++;
              return http.Response('', 204);
            }),
          );
          await expectLater(
            service.deleteAccount(
              username: 'nina',
              password: 'secret',
              sessionId: csrf ? 'session' : invalid,
              csrfToken: csrf ? invalid : 'csrf',
            ),
            throwsA(
              isA<ApiException>().having(
                (e) => e.code,
                'code',
                'invalid_session',
              ),
            ),
          );
          expect(calls, 0);
        },
      );
    }
  }

  for (final status in [
    200,
    201,
    202,
    301,
    302,
    307,
    400,
    401,
    403,
    429,
    500,
    503,
  ]) {
    test('$status bukan sukses; pesan aman dan tidak retry', () async {
      var calls = 0;
      final service = AccountDeletionService(
        baseUrl: 'https://api.example.test',
        client: MockClient((_) async {
          calls++;
          return http.Response(
            '{"error":{"message":"secret session-value csrf-value username salah","fields":{"username":["salah"]}}}',
            status,
            headers: {'location': 'https://evil.test', 'retry-after': '900'},
          );
        }),
      );
      await expectLater(
        service.deleteAccount(
          username: 'nina',
          password: 'secret',
          sessionId: 'session-value',
          csrfToken: 'csrf-value',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', status)
              .having((e) => e.fieldErrors, 'tanpa detail field', isEmpty)
              .having(
                (e) => e.toString(),
                'aman',
                isNot(
                  anyOf(
                    contains('secret'),
                    contains('session-value'),
                    contains('csrf-value'),
                    contains('username salah'),
                  ),
                ),
              )
              .having(
                (e) => e.message,
                'pesan',
                status == 400
                    ? 'Username atau kata sandi belum cocok. Periksa konfirmasi akun.'
                    : status == 401
                    ? 'Sesi login tidak valid. Silakan masuk kembali.'
                    : status == 403
                    ? 'Penghapusan akun ditolak. Akun tidak berhak atau verifikasi keamanan gagal.'
                    : status == 429
                    ? 'Terlalu banyak percobaan. Tunggu sebelum mencoba lagi.'
                    : 'Belum dapat memastikan penghapusan akun berhasil. Periksa status sesi atau masuk kembali; jangan langsung mengulang penghapusan.',
              ),
        ),
      );
      expect(calls, 1);
    });
  }

  test(
    '204 sukses dengan POST cookie sesi dan CSRF tanpa target akun',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response('', 204);
      });
      final service = AccountDeletionService(
        client: client,
        baseUrl: 'https://api.example.test',
      );

      await service.deleteAccount(
        username: 'nina',
        password: 'secret',
        sessionId: 'session-value',
        csrfToken: 'csrf-value',
      );

      expect(requests, hasLength(1));
      final request = requests.single;
      expect(request.method, 'POST');
      expect(
        request.url.toString(),
        'https://api.example.test/api/v1/accounts/delete/',
      );
      expect(jsonDecode(request.body), {
        'username': 'nina',
        'password': 'secret',
      });
      expect(request.headers['Content-Type'], 'application/json');
      expect(
        request.headers['Cookie'],
        'sessionid=session-value; csrftoken=csrf-value',
      );
      expect(request.headers['X-CSRFToken'], 'csrf-value');
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect(request.followRedirects, isFalse);
    },
  );
}
