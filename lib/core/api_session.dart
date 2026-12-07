import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

/// Error dari backend atau jaringan, dengan pesan yang siap ditampilkan.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
  });

  /// Bangun pesan dari respons error DRF. Backend Pakelagi memakai tiga bentuk:
  /// `{"detail": "..."}`, `{"field": ["pesan"]}`, dan
  /// `{"error": {"code": ..., "message": ..., "fields": {...}}}` (API akun).
  factory ApiException.fromResponse(http.Response response) {
    final status = response.statusCode;
    if (status >= 500) {
      return ApiException(_defaultMessage(status), statusCode: status);
    }
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
    } catch (_) {
      body = null;
    }

    String? message;
    String? code;
    var fields = <String, List<String>>{};
    if (body is Map) {
      final error = body['error'];
      if (error is Map) {
        code = _asText(error['code']);
        message = _asText(error['message']);
        fields = _fieldErrors(error['fields']);
      } else if (body['detail'] != null) {
        message = _asText(body['detail']);
        // Kompatibilitas DRF lama: 403 anonim tanpa envelope kode akun.
        if (status == 403 &&
            message == 'Authentication credentials were not provided.') {
          code = 'not_authenticated';
        }
      } else {
        fields = _fieldErrors(body);
        final general = fields.remove('non_field_errors');
        if (general != null && general.isNotEmpty) message = general.first;
      }
    }

    // Pesan bawaan DRF berbahasa Inggris (misalnya "Authentication credentials
    // were not provided." atau "CSRF Failed"); tampilkan versi yang jelas saja.
    if (status == 401 || status == 403) {
      if (message == null || !message.toLowerCase().contains('profil')) {
        message = _defaultMessage(status);
      }
    }
    // 404 DRF juga berbahasa Inggris ("No Listing matches the given query.").
    if (status == 404) message = _defaultMessage(status);
    return ApiException(
      message ?? _defaultMessage(status, hasFields: fields.isNotEmpty),
      statusCode: status,
      code: code,
      fieldErrors: fields,
    );
  }

  final String message;

  /// `null` berarti request tidak sampai ke server (offline, timeout, dst.).
  final int? statusCode;
  final String? code;

  /// Error per field dari validasi form backend, misalnya `{"title": [...]}`.
  final Map<String, List<String>> fieldErrors;

  bool get isNetworkError => statusCode == null;

  /// 403 dari permission `HasCompleteProfile` backend ("Lengkapi profil ...").
  /// Jangan hanya mencari kata "profil": pesan default 403 ("... berprofil
  /// lengkap ...") juga mengandungnya, sehingga sesi habis ikut terbaca
  /// sebagai profil belum lengkap.
  bool get isProfileIncomplete =>
      statusCode == 403 &&
      (code == 'profile_incomplete' ||
          (code == null && message.toLowerCase().contains('lengkapi profil')));

  String? fieldError(String field) {
    final messages = fieldErrors[field];
    if (messages == null || messages.isEmpty) return null;
    return messages.join(' ');
  }

  static String? _asText(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static Map<String, List<String>> _fieldErrors(Object? raw) {
    final result = <String, List<String>>{};
    if (raw is! Map) return result;
    raw.forEach((key, value) {
      if (value is List) {
        result[key.toString()] = [for (final item in value) item.toString()];
      } else if (value != null) {
        result[key.toString()] = [value.toString()];
      }
    });
    return result;
  }

  static String _defaultMessage(int status, {bool hasFields = false}) {
    if (status == 400 || hasFields) return 'Periksa kembali data yang dikirim.';
    if (status == 401 || status == 403) {
      return 'Masuk dengan akun berprofil lengkap untuk melanjutkan.';
    }
    if (status == 404) return 'Data tidak ditemukan atau sudah tidak tersedia.';
    if (status == 409) {
      return 'Permintaan bertabrakan dengan status data saat ini.';
    }
    if (status == 429) return 'Terlalu banyak percobaan. Coba lagi nanti.';
    if (status >= 500) return 'Server sedang bermasalah. Coba lagi nanti.';
    return 'Permintaan gagal (kode $status).';
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Akun yang sedang login.
class SessionAccount {
  const SessionAccount({
    required this.id,
    required this.username,
    required this.email,
  });

  factory SessionAccount.fromJson(Map<String, dynamic> json) => SessionAccount(
    id: (json['id'] as num?)?.toInt() ?? 0,
    username: json['username']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
  );

  final int id;
  final String username;
  final String email;
}

/// Klien HTTP bersama untuk backend Django Pakelagi.
///
/// Backend memakai Django session authentication, jadi klien menyimpan cookie
/// `sessionid` dan `csrftoken` sendiri, lalu mengirim header `X-CSRFToken`
/// dan `Referer` untuk request yang mengubah data (lihat README backend).
class ApiSession extends ChangeNotifier {
  ApiSession({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = _trimSlash(baseUrl ?? ApiConfig.baseUrl);

  /// Instance yang dipakai aplikasi. Test membuat instance sendiri.
  static final ApiSession instance = ApiSession();

  final http.Client _client;
  final String baseUrl;
  final Map<String, String> _cookies = {};

  SessionAccount? _account;
  bool _profileComplete = false;
  bool _sessionExpired = false;
  bool get sessionExpired => _sessionExpired;
  bool _isModerator = false;
  String? _next;
  String _displayName = '';

  String get displayName => _displayName;

  /// Ringkasan in-memory dari modul profil, bukan penyimpanan profil persisten.
  void updateProfileSummary({required String displayName}) {
    _displayName = displayName;
    notifyListeners();
  }

  bool get isModerator => _isModerator;

  /// Petunjuk endpoint lokal saja; bukan URL redirect bebas.
  String? get next => _next;

  SessionAccount? get account => _account;
  bool get isLoggedIn => _account != null;
  bool get profileComplete => _profileComplete;

  /// Endpoint khusus member listing butuh login dan profil lengkap.
  bool get canManageListings => isLoggedIn && _profileComplete;

  @visibleForTesting
  Map<String, String> get cookies => Map.unmodifiable(_cookies);

  /// Dipanggil modul profil setelah profil dilengkapi.
  void setProfileComplete(bool value) {
    if (_profileComplete == value) return;
    _profileComplete = value;
    notifyListeners();
  }

  Uri apiUri(String path, [Map<String, dynamic>? query]) {
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    final uri = Uri.parse('$baseUrl${ApiConfig.apiPrefix}/$cleanPath');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  /// GET ke `/api/v1/<path>` dan kembalikan JSON yang sudah di-decode.
  Future<dynamic> getJson(String path, {Map<String, dynamic>? query}) async {
    final response = await _send('GET', apiUri(path, query));
    return _decode(response);
  }

  /// POST/PATCH/PUT/DELETE ke `/api/v1/<path>`. Body dikirim sebagai JSON.
  Future<dynamic> sendJson(String method, String path, {Object? body}) async {
    await _ensureCsrfToken();
    final response = await _send(method, apiUri(path), body: body);
    if (response.statusCode == 403) {
      final error = ApiException.fromResponse(response);
      if (error.code == 'csrf_failed' ||
          response.body.toLowerCase().contains('csrf')) {
        _cookies.remove('csrftoken');
        try {
          await _ensureCsrfToken();
        } on ApiException {
          // Biarkan percobaan berikutnya mengambil token; POST tidak diulang.
        }
      }
    }
    return _decode(response);
  }

  Future<SessionAccount> register(
    String username,
    String password,
    String passwordConfirmation,
  ) async {
    final data = await sendJson(
      'POST',
      'accounts/register/',
      body: {
        'username': username.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
    if (data is! Map<String, dynamic> || data['account'] is! Map) {
      throw const ApiException('Respons registrasi dari server tidak valid.');
    }
    _account = SessionAccount.fromJson(
      Map<String, dynamic>.from(data['account'] as Map),
    );
    _displayName = '';
    _sessionExpired = false;
    _profileComplete = data['profile_complete'] == true;
    _isModerator = data['is_moderator'] == true;
    _next = data['next'] == '/api/v1/profiles/' ? '/api/v1/profiles/' : null;
    notifyListeners();
    return _account!;
  }

  Future<SessionAccount> login(String username, String password) async {
    dynamic data;
    try {
      data = await sendJson(
        'POST',
        'accounts/login/',
        body: {'username': username.trim(), 'password': password},
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        throw const ApiException(
          'Username atau kata sandi belum cocok. Coba lagi.',
          statusCode: 401,
          code: 'invalid_credentials',
        );
      }
      rethrow;
    }
    if (data is! Map<String, dynamic> || data['account'] is! Map) {
      throw const ApiException('Respons login dari server tidak valid.');
    }
    _account = SessionAccount.fromJson(
      Map<String, dynamic>.from(data['account'] as Map),
    );
    _displayName = '';
    _sessionExpired = false;
    _profileComplete = data['profile_complete'] == true;
    _isModerator = data['is_moderator'] == true;
    final expectedNext = _profileComplete
        ? '/api/v1/profiles/me/'
        : '/api/v1/profiles/';
    _next = data['next'] == expectedNext ? expectedNext : null;
    notifyListeners();
    return _account!;
  }

  /// Error aman dikembalikan agar pemanggil dapat memberi feedback tanpa
  /// membuat pemanggil lama yang mengabaikan hasil melempar error tak tertangani.
  Future<ApiException?> logout() async {
    try {
      await sendJson('POST', 'accounts/logout/');
      return null;
    } on ApiException catch (error) {
      return error;
    } finally {
      markSessionExpired(expired: false);
    }
  }

  void markSessionExpired({bool expired = true}) {
    _sessionExpired = expired;
    _cookies.clear();
    _account = null;
    _profileComplete = false;
    _isModerator = false;
    _displayName = '';
    _next = null;
    notifyListeners();
  }

  Future<void> _ensureCsrfToken() async {
    if (_cookies.containsKey('csrftoken')) return;
    // Halaman login web mengirim cookie csrftoken (README backend, langkah 1).
    await _send(
      'GET',
      Uri.parse('$baseUrl/accounts/login/'),
      accept: 'text/html',
    );
    if (!_cookies.containsKey('csrftoken')) {
      throw const ApiException(
        'Gagal menyiapkan token keamanan. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Object? body,
    String accept = 'application/json',
  }) async {
    final request = http.Request(method, uri);
    request.headers['Accept'] = accept;
    if (_cookies.isNotEmpty) {
      request.headers['Cookie'] = _cookies.entries
          .map((e) => '${e.key}=${e.value}')
          .join('; ');
    }
    if (method != 'GET' && method != 'HEAD') {
      final token = _cookies['csrftoken'];
      if (token != null) request.headers['X-CSRFToken'] = token;
      // Django mewajibkan Referer/Origin dari origin yang sama untuk HTTPS.
      request.headers['Referer'] = '$baseUrl/';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
    }

    try {
      final streamed = await _client.send(request).timeout(ApiConfig.timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(ApiConfig.timeout);
      _storeCookies(response.headers['set-cookie']);
      return response;
    } on TimeoutException {
      throw const ApiException(
        'Server terlalu lama merespons. Coba lagi sebentar lagi.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        'Tidak bisa terhubung ke server. Periksa koneksi internetmu.',
      );
    }
  }

  dynamic _decode(http.Response response) {
    final status = response.statusCode;
    if (status < 200 || status >= 300) {
      final error = ApiException.fromResponse(response);
      if (status == 401 ||
          (status == 403 &&
              const {
                'not_authenticated',
                'session_expired',
              }.contains(error.code))) {
        markSessionExpired(expired: isLoggedIn || _sessionExpired);
      } else if (error.isProfileIncomplete) {
        setProfileComplete(false);
      }
      throw error;
    }
    if (response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
    } on FormatException {
      throw ApiException(
        'Respons server tidak bisa dibaca.',
        statusCode: status,
      );
    }
  }

  // package:http menggabungkan beberapa header Set-Cookie dengan koma, padahal
  // atribut `expires` juga berisi koma. Pisahkan hanya di koma yang diikuti
  // `nama=` cookie berikutnya.
  static final RegExp _cookieSeparator = RegExp(r',(?=\s*[^;,=\s]+=)');

  void _storeCookies(String? header) {
    if (header == null || header.isEmpty) return;
    for (final cookie in header.split(_cookieSeparator)) {
      final parts = cookie.split(';');
      final pair = parts.first;
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      final name = pair.substring(0, eq).trim();
      final value = pair.substring(eq + 1).trim();
      final attributes = parts.skip(1).map((a) => a.trim().toLowerCase());
      final expired =
          value.isEmpty ||
          value == '""' ||
          attributes.any((a) => a == 'max-age=0' || a.startsWith('max-age=-'));
      if (expired) {
        _cookies.remove(name);
      } else {
        _cookies[name] = value;
      }
    }
  }

  static String _trimSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}
