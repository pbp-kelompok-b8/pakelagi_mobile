import '../../core/api_session.dart';

/// Adapter harus terikat pada akun, revision, dan origin sesi Django yang sama.
/// deleteAccount selesai normal hanya setelah service menerima 204.
/// clearLocalSession wajib sinkron, idempoten, dan menghapus cookie/CSRF lokal
/// tanpa request jaringan. Jangan implementasikan memakai logout server.
abstract interface class AccountDeletionAdapter {
  Future<void> deleteAccount(String username, String password);
  void clearLocalSession();
}

enum DeletionOutcome { deleted, expired, rejected, uncertain, stale }

/// Tidak menyimpan username/password; adapter produksi belum tersedia.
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
      if (revision != session.authenticationRevision) {
        return DeletionOutcome.stale;
      }
      if (error.statusCode == 401) {
        clearForLogin();
        return DeletionOutcome.expired;
      }
      return const [400, 403, 429].contains(error.statusCode)
          ? DeletionOutcome.rejected
          : DeletionOutcome.uncertain;
    } catch (_) {
      return revision == session.authenticationRevision
          ? DeletionOutcome.uncertain
          : DeletionOutcome.stale;
    }
    if (revision != session.authenticationRevision) {
      return DeletionOutcome.stale;
    }
    adapter.clearLocalSession();
    session.markSessionExpired(expired: false);
    return DeletionOutcome.deleted;
  }
}
