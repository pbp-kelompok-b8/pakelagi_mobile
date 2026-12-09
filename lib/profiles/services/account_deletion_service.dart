import '../../core/api_session.dart';

/// Penghapusan akun melalui token in-memory milik sesi API bersama.
class AccountDeletionService {
  AccountDeletionService({required this.session});

  static const _unknownOutcome =
      'Belum dapat memastikan penghapusan akun berhasil. Periksa status sesi atau masuk kembali; jangan langsung mengulang penghapusan.';

  final ApiSession session;

  /// Hanya 204 dianggap sukses. Pembersihan sesi setelah sukses ditangani
  /// koordinator pemulihan; 401 tetap mengakhiri sesi melalui ApiSession.
  /// Jangan retry otomatis: timeout tidak membatalkan operasi di server.
  Future<void> deleteAccount({
    required String username,
    required String password,
  }) async {
    try {
      await session.sendJson(
        'POST',
        'accounts/delete/',
        body: {'username': username, 'password': password},
        expectedStatusCode: 204,
        updateProfileIncomplete: false,
      );
    } on ApiException catch (error) {
      final status = error.statusCode;
      throw ApiException(
        switch (status) {
          400 =>
            'Username atau kata sandi belum cocok. Periksa konfirmasi akun.',
          401 => 'Sesi login tidak valid. Silakan masuk kembali.',
          403 => 'Penghapusan akun ditolak. Akun tidak berhak atau verifikasi keamanan gagal.',
          429 => 'Terlalu banyak percobaan. Tunggu sebelum mencoba lagi.',
          _ => _unknownOutcome,
        },
        statusCode: status,
        code: switch (status) {
          400 || 403 => 'deletion_failed',
          401 => 'session_expired',
          429 => 'rate_limited',
          _ => 'outcome_unknown',
        },
      );
    } catch (_) {
      // Jangan teruskan exception transport yang dapat membawa kredensial.
      throw const ApiException(_unknownOutcome, code: 'outcome_unknown');
    }
  }
}
