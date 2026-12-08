import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_session.dart';
import '../../core/api_config.dart';

/// Transport khusus sesi Django, bukan autentikasi token ApiSession.
/// Client dimiliki pemanggil; gunakan client tanpa retry, logging kredensial,
/// atau persistensi request. Adapter autentikasi memasok cookie sesi terkini.
class AccountDeletionService {
  AccountDeletionService({
    required this.client,
    required String baseUrl,
    this.timeout = ApiConfig.timeout,
  }) : _endpoint = _endpointFor(baseUrl);

  static Uri _endpointFor(String baseUrl) {
    final origin = Uri.tryParse(baseUrl);
    if (origin == null ||
        origin.scheme != 'https' ||
        origin.host.isEmpty ||
        origin.userInfo.isNotEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        (origin.path.isNotEmpty && origin.path != '/')) {
      throw const ApiException(
        'Origin API harus berupa origin HTTPS yang valid.',
        code: 'invalid_origin',
      );
    }
    return origin.resolve('/api/v1/accounts/delete/');
  }

  static const _unknownOutcome =
      'Belum dapat memastikan penghapusan akun berhasil. Periksa status sesi atau masuk kembali; jangan langsung mengulang penghapusan.';

  final http.Client client;
  final Uri _endpoint;
  final Duration timeout;

  /// Selesai normal hanya untuk 204; tidak mengubah ApiSession atau navigasi.
  /// Pemanggil harus menangani pembersihan sesi setelah sukses/401 sebelum
  /// mengaktifkan UI. Jangan retry otomatis, termasuk setelah outcome_unknown.
  /// Cookie harus berasal dari login Django pada origin HTTPS yang sama,
  /// bukan dari input pengguna atau hasil konversi token autentikasi.
  Future<void> deleteAccount({
    required String username,
    required String password,
    required String sessionId,
    required String csrfToken,
  }) async {
    // RFC 6265 cookie-octet: cegah injeksi header maupun cookie target lain.
    final cookieValue = RegExp(
      r'^[\x21\x23-\x2B\x2D-\x3A\x3C-\x5B\x5D-\x7E]+$',
    );
    if (!cookieValue.hasMatch(sessionId) || !cookieValue.hasMatch(csrfToken)) {
      throw const ApiException(
        'Sesi atau verifikasi keamanan tidak tersedia. Silakan masuk kembali.',
        code: 'invalid_session',
      );
    }
    final request = http.Request('POST', _endpoint)
      ..followRedirects = false
      ..headers.addAll({
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Cookie': 'sessionid=$sessionId; csrftoken=$csrfToken',
        'X-CSRFToken': csrfToken,
      })
      ..body = jsonEncode({'username': username, 'password': password});
    final int status;
    try {
      // Tidak ada retry. Timeout tidak berarti operasi server dibatalkan.
      status = await (() async {
        final response = await client.send(request);
        await response.stream.drain<void>();
        return response.statusCode;
      })().timeout(timeout);
    } catch (_) {
      // Jangan meneruskan exception transport: dapat membawa URL/header/body.
      throw const ApiException(_unknownOutcome, code: 'outcome_unknown');
    }
    if (status == 204) return;
    throw ApiException(
      switch (status) {
        400 => 'Username atau kata sandi belum cocok. Periksa konfirmasi akun.',
        401 => 'Sesi login tidak valid. Silakan masuk kembali.',
        403 => 'Penghapusan akun ditolak. Akun tidak berhak atau verifikasi keamanan gagal.',
        429 => 'Terlalu banyak percobaan. Tunggu sebelum mencoba lagi.',
        _ => _unknownOutcome,
      },
      statusCode: status,
      code: status == 401
          ? 'session_expired'
          : status == 429
          ? 'rate_limited'
          : 'deletion_failed',
    );
  }
}
