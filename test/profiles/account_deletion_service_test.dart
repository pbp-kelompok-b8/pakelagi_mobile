import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/services/account_deletion_service.dart';

void main() {
  for (final status in [204, 400, 403, 429, 401, 500, 200]) {
    test(
      'token deletion status $status preserves contract without retry',
      () async {
        final calls = <http.Request>[];
        final session = ApiSession(
          client: MockClient((r) async {
            if (r.url.path.endsWith('/token/')) {
              return http.Response(
                '{"token":"secret-token","account":{"id":7,"username":"nina"},"profile_complete":true}',
                200,
              );
            }
            calls.add(r);
            return http.Response(
              status == 204 ? '' : '{"error":{"code":"profile_incomplete","message":"secret password server debug"}}',
              status,
            );
          }),
        );
        addTearDown(session.dispose);
        await session.login('nina', 'password');
        final result = AccountDeletionService(session: session)
            .deleteAccount(username: 'nina', password: 'confirmation');
        if (status == 204) {
          await result;
        } else {
          await expectLater(
            result,
            throwsA(
              isA<ApiException>().having(
                (e) => e.message.contains('server debug'),
                'safe message',
                isFalse,
              ),
            ),
          );
        }
        expect(calls, hasLength(1));
        expect(calls.single.method, 'POST');
        expect(calls.single.url.path, '/api/v1/accounts/delete/');
        expect(calls.single.headers['Authorization'], 'Token secret-token');
        expect(calls.single.headers.containsKey('Cookie'), isFalse);
        expect(calls.single.headers.containsKey('X-CSRFToken'), isFalse);
        expect(calls.single.followRedirects, isFalse);
        expect(jsonDecode(calls.single.body), {
          'username': 'nina',
          'password': 'confirmation',
        });
        expect(session.isLoggedIn, status != 401);
        expect(session.profileComplete, status != 401);
      },
    );
  }
  for (final error in [
    TimeoutException('secret'),
    http.ClientException('secret'),
  ]) {
    test('transport $error is uncertain and never retried', () async {
      var calls = 0;
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"t","account":{"id":1,"username":"nina"},"profile_complete":true}',
              200,
            );
          }
          calls++;
          throw error;
        }),
      );
      await session.login('nina', 'password');
      await expectLater(
        AccountDeletionService(session: session)
            .deleteAccount(username: 'nina', password: 'confirmation'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'uncertain',
            'outcome_unknown',
          ),
        ),
      );
      expect(calls, 1);
    });
  }
}
