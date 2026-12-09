import '../../core/api_session.dart';
import 'account_deletion_service.dart';

/// Transport produksi menggunakan token dari sesi bersama, tanpa cookie/CSRF.
class TokenAccountDeletionAdapter implements AccountDeletionAdapter {
  TokenAccountDeletionAdapter(this.session);
  final ApiSession session;
  @override
  Future<void> deleteAccount(String username, String password) =>
      AccountDeletionService(session: session)
          .deleteAccount(username: username, password: password);
  @override
  void clearLocalSession() {
    // Tidak ada state transport terpisah; koordinator membersihkan ApiSession.
  }
}

/// Adapter terikat pada akun/revision sesi yang sama.
/// deleteAccount selesai normal hanya setelah 204; clearLocalSession sinkron,
/// idempoten dan tidak mengirim logout atau request jaringan.
abstract interface class AccountDeletionAdapter {
  Future<void> deleteAccount(String username, String password);
  void clearLocalSession();
}

enum DeletionOutcome { deleted, expired, rejected, uncertain, stale }

/// Tidak menyimpan username/password konfirmasi.
class AccountDeletionRecovery {
  AccountDeletionRecovery({required this.session, required this.adapter});
  final ApiSession session;
  final AccountDeletionAdapter adapter;

  /// Pemulihan eksplisit pengguna, bukan bukti bahwa akun telah dihapus.
  void clearForLogin() {
    adapter.clearLocalSession();
    session.markSessionExpired();
  }

  Future<DeletionOutcome> submit(String username, String password) async {
    final revision = session.authenticationRevision;
    if (!session.isLoggedIn) return DeletionOutcome.stale;
    try {
      await adapter.deleteAccount(username, password);
    } on ApiException catch (error) {
      if (error.statusCode == 401 &&
          !session.isLoggedIn &&
          session.sessionExpired) {
        return DeletionOutcome.expired;
      }
      if (revision != session.authenticationRevision) {
        return DeletionOutcome.stale;
      }
      if (error.statusCode == 401) {
        clearForLogin();
        return DeletionOutcome.expired;
      }
      if (const [400, 403, 429].contains(error.statusCode)) {
        return DeletionOutcome.rejected;
      }
      clearForLogin();
      return DeletionOutcome.uncertain;
    } catch (_) {
      if (revision != session.authenticationRevision) {
        return DeletionOutcome.stale;
      }
      clearForLogin();
      return DeletionOutcome.uncertain;
    }
    if (revision != session.authenticationRevision) {
      return DeletionOutcome.stale;
    }
    adapter.clearLocalSession();
    session.markSessionExpired(expired: false);
    return DeletionOutcome.deleted;
  }
}
