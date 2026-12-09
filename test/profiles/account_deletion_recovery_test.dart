import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/services/account_deletion_recovery.dart';

class Adapter implements AccountDeletionAdapter {
  final pending = Completer<void>();
  int clears = 0;
  @override
  Future<void> deleteAccount(String username, String password) =>
      pending.future;
  @override
  void clearLocalSession() {
    clears++;
  }
}

void main() {
  Future<ApiSession> login() async {
    final session = ApiSession(
      client: MockClient(
        (_) async => http.Response(
          '{"token":"t","account":{"id":1,"username":"nina"},"profile_complete":true,"is_moderator":true}',
          200,
        ),
      ),
    );
    await session.login('nina', 'secret');
    session.updateProfileSummary(displayName: 'Privat');
    addTearDown(session.dispose);
    return session;
  }

  for (final status in [400, 401, 403, 429, 500, null]) {
    test('recovery status $status tidak mengklaim sukses', () async {
      final session = await login();
      final adapter = Adapter();
      final recovery = AccountDeletionRecovery(
        session: session,
        adapter: adapter,
      );
      final result = recovery.submit('nina', 'secret');
      adapter.pending.completeError(
        ApiException('unsafe secret', statusCode: status),
      );
      expect(
        await result,
        status == 401
            ? DeletionOutcome.expired
            : status == null || status >= 500
            ? DeletionOutcome.uncertain
            : DeletionOutcome.rejected,
      );
      final rejected = const [400, 403, 429].contains(status);
      expect(session.isLoggedIn, rejected);
      expect(adapter.clears, rejected ? 0 : 1);
    });
  }
  for (final status in [401, 500, null]) {
    test('error tertunda $status tidak menghapus sesi pengganti', () async {
      final session = await login();
      final adapter = Adapter();
      final recovery = AccountDeletionRecovery(
        session: session,
        adapter: adapter,
      );
      final result = recovery.submit('nina', 'secret');
      await session.login('nina', 'new');
      final revision = session.authenticationRevision;
      adapter.pending.completeError(
        ApiException('Jangan tampilkan kredensial', statusCode: status),
      );
      expect(await result, DeletionOutcome.stale);
      expect(session.authenticationRevision, revision);
      expect(session.isLoggedIn, isTrue);
      expect(adapter.clears, 0);
    });
  }

  test('respons lama tidak menghapus sesi baru', () async {
    final session = await login();
    final adapter = Adapter();
    final recovery = AccountDeletionRecovery(
      session: session,
      adapter: adapter,
    );
    final result = recovery.submit('nina', 'secret');
    await session.login('nina', 'new');
    adapter.pending.complete();
    expect(await result, DeletionOutcome.stale);
    expect(session.isLoggedIn, isTrue);
    expect(adapter.clears, 0);
  });
  test(
    '204 membersihkan adapter dan seluruh ringkasan sesi tanpa logout API',
    () async {
      final session = await login();
      final adapter = Adapter();
      final recovery = AccountDeletionRecovery(
        session: session,
        adapter: adapter,
      );
      final result = recovery.submit('nina', 'secret');
      adapter.pending.complete();
      expect(await result, DeletionOutcome.deleted);
      expect(adapter.clears, 1);
      expect(session.account, isNull);
      expect(session.token, isNull);
      expect(session.profileComplete, isFalse);
      expect(session.isModerator, isFalse);
      expect(session.displayName, isEmpty);
      expect(session.sessionExpired, isFalse);
    },
  );
}
