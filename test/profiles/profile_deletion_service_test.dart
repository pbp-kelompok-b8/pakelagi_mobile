import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/services/profile_service.dart';
import 'package:pakelagi_mobile/profiles/models/profile.dart';

const loginBody =
    '{"token":"abc","account":{"id":42,"username":"nina"},"profile_complete":true,"is_moderator":true}';
const ownBody =
    '{"profile":{"user_id":42,"display_name":"Nina"},"account":{"username":"nina","email":"nina@example.com"}}';

Future<ApiSession> loggedIn(
  Future<http.Response> Function(http.Request) handler,
) async {
  final session = ApiSession(
    client: MockClient((request) async {
      if (request.url.path.endsWith('/auth/token/')) {
        return http.Response(loginBody, 200);
      }
      return handler(request);
    }),
  );
  await session.login('nina', 'password');
  session.updateProfileSummary(displayName: 'Nina');
  return session;
}

void main() {
  test('old incomplete response cannot invalidate recreated profile', () async {
    final pending = Completer<http.Response>();
    final session = await loggedIn((r) async {
      if (r.method == 'DELETE') return http.Response('', 204);
      if (r.method == 'POST') return http.Response(ownBody, 201);
      return pending.future;
    });
    final service = ProfileService(session);
    final old = service.fetchOwn();
    final assertion = expectLater(old, throwsA(isA<ApiException>()));
    await service.deleteOwn();
    await service.onboard(const ProfileInput(displayName: 'Nina'));
    pending.complete(
      http.Response('{"error":{"code":"profile_incomplete"}}', 403),
    );
    await assertion;
    expect(session.profileComplete, isTrue);
    expect(session.displayName, 'Nina');
  });

  test('malformed unexpected success is uncertain invalid_response', () async {
    final session = await loggedIn((_) async => http.Response('<proxy>', 200));
    await expectLater(
      ProfileService(session).deleteOwn(),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
      ),
    );
    expect(session.profileComplete, isTrue);
  });

  for (final operation in ['own', 'public', 'patch']) {
    test(
      'pending $operation before deletion cannot restore removed data',
      () async {
        final pending = Completer<http.Response>();
        final session = await loggedIn((r) async {
          if (r.method == 'DELETE') return http.Response('', 204);
          return pending.future;
        });
        session.setProfileComplete(false);
        final service = ProfileService(session);
        final Future<Object?> result;
        if (operation == 'public') {
          result = service.fetchPublic(42);
        } else if (operation == 'patch') {
          result = service.update(
            OwnProfile.fromJson(jsonDecode(ownBody)),
            const ProfileInput(displayName: 'Changed'),
          );
        } else {
          result = service.fetchOwn();
        }
        final assertion = expectLater(
          result,
          throwsA(
            isA<ApiException>().having((e) => e.code, 'stale', 'stale_profile'),
          ),
        );
        await service.deleteOwn();
        pending.complete(http.Response(ownBody, 200));
        await assertion;
        expect(session.displayName, isEmpty);
        expect(session.profileComplete, isFalse);
      },
    );
  }

  test(
    'uncertain DELETE is not retried; safe GET verifies removed profile',
    () async {
      final methods = <String>[];
      final session = await loggedIn((r) async {
        methods.add(r.method);
        if (r.method == 'DELETE') throw http.ClientException('offline');
        return http.Response('{"error":{"code":"profile_incomplete"}}', 403);
      });
      final service = ProfileService(session);
      await expectLater(
        service.deleteOwn(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isNetworkError,
            'network',
            isTrue,
          ),
        ),
      );
      expect(session.displayName, 'Nina');
      expect(session.profileComplete, isTrue);
      expect(await service.checkDeletionStatus(), isTrue);
      expect(methods, ['DELETE', 'GET']);
      expect(session.displayName, isEmpty);
      expect(session.profileComplete, isFalse);
      expect(session.token, 'abc');
      expect(session.profileRevision, 1);
    },
  );

  test(
    'DELETE 403 profile_incomplete retains summary and does not onboard',
    () async {
      final session = await loggedIn(
        (_) async => http.Response(
          '{"error":{"code":"profile_incomplete","message":"Lengkapi profil"}}',
          403,
        ),
      );
      final revision = session.profileRevision;
      await expectLater(
        ProfileService(session).deleteOwn(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
      );
      expect(session.profileComplete, isTrue);
      expect(session.displayName, 'Nina');
      expect(session.profileRevision, revision);
      expect(session.token, 'abc');
    },
  );

  test(
    '204 deletes only profile with one authenticated bodyless DELETE',
    () async {
      final calls = <http.Request>[];
      final session = await loggedIn((request) async {
        calls.add(request);
        return http.Response('', 204);
      });
      final authenticationRevision = session.authenticationRevision;
      final profileRevision = session.profileRevision;
      var notifications = 0;
      session.addListener(() => notifications++);
      await ProfileService(session).deleteOwn();
      expect(calls, hasLength(1));
      expect(calls.single.method, 'DELETE');
      expect(calls.single.url.path, '/api/v1/profiles/me/');
      expect(calls.single.headers['Authorization'], 'Token abc');
      expect(calls.single.body, isEmpty);
      expect(session.isLoggedIn, isTrue);
      expect(session.account!.id, 42);
      expect(session.token, 'abc');
      expect(session.isModerator, isTrue);
      expect(session.authenticationRevision, authenticationRevision);
      expect(session.profileRevision, profileRevision + 1);
      expect(session.displayName, isEmpty);
      expect(session.profileComplete, isFalse);
      expect(notifications, 1);
    },
  );
}
