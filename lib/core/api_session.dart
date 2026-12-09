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
      final lowerMessage = message?.toLowerCase() ?? '';
      if (code == 'profile_incomplete' ||
          lowerMessage.contains('lengkapi profil')) {
        message = message ?? 'Lengkapi profil terlebih dahulu.';
      } else if (code == 'csrf_failed' || lowerMessage.contains('csrf')) {
        message =
            'Verifikasi keamanan gagal. Muat ulang aplikasi lalu coba lagi.';
      } else if (status == 401) {
        message = 'Username atau kata sandi belum cocok. Coba lagi.';
      } else if (code == 'not_authenticated' ||
          code == 'session_expired' ||
          lowerMessage.contains(
            'authentication credentials were not provided',
          )) {
        message = 'Sesi login tidak valid. Silakan masuk kembali.';
      } else if (message == null || !lowerMessage.contains('diizinkan')) {
        message =
            'Akses ditolak. Pastikan akun memiliki izin untuk tindakan ini.';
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

  bool get isNetworkError => statusCode == null && code != 'invalid_response';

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
    if (status == 401) {
      return 'Username atau kata sandi belum cocok. Coba lagi.';
    }
    if (status == 403) {
      return 'Sesi login tidak valid atau akses ditolak. Silakan masuk kembali.';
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
/// Token hanya disimpan di memori dan dikirim ke origin backend yang sama.
/// Tidak menggunakan cookie browser, CSRF, atau penyimpanan token persisten.
class ApiSession extends ChangeNotifier {
  ApiSession({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = _trimSlash(baseUrl ?? ApiConfig.baseUrl);

  /// Instance yang dipakai aplikasi. Test membuat instance sendiri.
  static final ApiSession instance = ApiSession();

  final http.Client _client;
  final String baseUrl;
  String? _token;
  int _authenticationRevision = 0;
  int _profileRevision = 0;

  /// Bertambah ketika data profil dihapus; respons profil lama harus diabaikan.
  int get profileRevision => _profileRevision;

  /// Hapus ringkasan profil tanpa mengubah identitas atau token akun.
  void clearProfileSummary() {
    _profileRevision++;
    _displayName = '';
    _profileComplete = false;
    notifyListeners();
  }

  /// Berubah setiap autentikasi atau penghapusan sesi, termasuk akun yang sama.
  int get authenticationRevision => _authenticationRevision;

  SessionAccount? _account;
  bool _profileComplete = false;
  bool _sessionExpired = false;
  bool get sessionExpired => _sessionExpired;
  bool _isModerator = false;
  String? _next;
  String _displayName = '';

  String get displayName => _displayName;

  /// Ringkasan in-memory dari modul profil, bukan penyimpanan profil persisten.
  void updateProfileSummary({
    required String displayName,
    bool? profileComplete,
    bool? isModerator,
  }) {
    _displayName = displayName;
    if (profileComplete != null) _profileComplete = profileComplete;
    if (isModerator != null) _isModerator = isModerator;
    notifyListeners();
  }

  bool get isModerator => _isModerator;

  /// Petunjuk endpoint lokal saja; bukan URL redirect bebas.
  String? get next => _next;

  SessionAccount? get account => _account;
  bool get isLoggedIn => _account != null && _token != null;
  bool get profileComplete => _profileComplete;

  /// Endpoint khusus member listing butuh login dan profil lengkap.
  bool get canManageListings => isLoggedIn && _profileComplete;

  @visibleForTesting
  String? get token => _token;

  /// Dipanggil modul profil setelah profil dilengkapi.
  void setProfileComplete(bool value) {
    if (_profileComplete == value) return;
    _profileComplete = value;
    notifyListeners();
  }

  /// Dipanggil modul listing setelah mengecek endpoint moderasi.
  void setModerator(bool value) {
    if (_isModerator == value) return;
    _isModerator = value;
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
    final profileRevision = _profileRevision;
    final response = await _send('GET', apiUri(path, query));
    return _decode(
      response,
      updateProfileIncomplete: profileRevision == _profileRevision,
    );
  }

  /// POST/PATCH/PUT/DELETE ke `/api/v1/<path>`. Body dikirim sebagai JSON.
  Future<dynamic> sendJson(
    String method,
    String path, {
    Object? body,
    int? expectedStatusCode,
    bool updateProfileIncomplete = true,
  }) async {
    final profileRevision = _profileRevision;
    final response = await _send(method, apiUri(path), body: body);
    if (expectedStatusCode != null &&
        response.statusCode >= 200 &&
        response.statusCode < 300 &&
        response.statusCode != expectedStatusCode) {
      throw ApiException(
        'Respons server tidak sesuai dengan tindakan yang diminta.',
        statusCode: response.statusCode,
        code: 'invalid_response',
      );
    }
    final data = _decode(
      response,
      expireSession: path != 'auth/token/',
      updateProfileIncomplete:
          updateProfileIncomplete && profileRevision == _profileRevision,
    );
    return data;
  }

  Future<SessionAccount> register(
    String username,
    String password,
    String passwordConfirmation,
  ) async {
    final data = await sendJson(
      'POST',
      'auth/register/',
      body: {
        'username': username.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
    if (data is! Map<String, dynamic> ||
        data['account'] is! Map ||
        data['token'] is! String ||
        (data['token'] as String).trim().isEmpty) {
      throw const ApiException('Respons registrasi dari server tidak valid.');
    }
    _authenticationRevision++;
    _token = (data['token'] as String).trim();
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
        'auth/token/',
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
    if (data is! Map<String, dynamic> ||
        data['account'] is! Map ||
        data['token'] is! String ||
        (data['token'] as String).trim().isEmpty) {
      throw const ApiException('Respons login dari server tidak valid.');
    }
    _authenticationRevision++;
    _token = (data['token'] as String).trim();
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
    final revision = _authenticationRevision;
    final token = _token;
    try {
      // Revokasi harus tetap dibaca meski akun lain masuk saat request berjalan.
      final response = await _send(
        'POST',
        apiUri('auth/logout/'),
        rejectStale: false,
      );
      _decode(response, expireSession: false);
      return null;
    } on ApiException catch (error) {
      return error;
    } finally {
      // Hapus sesi yang logout, bukan akun baru yang masuk saat request berjalan.
      if (revision == _authenticationRevision || _token == token) {
        markSessionExpired(expired: false);
      }
    }
  }

  void markSessionExpired({bool expired = true}) {
    _authenticationRevision++;
    _sessionExpired = expired;
    _token = null;
    _account = null;
    _profileComplete = false;
    _isModerator = false;
    _displayName = '';
    _next = null;
    notifyListeners();
  }

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Object? body,
    String accept = 'application/json',
    bool rejectStale = true,
  }) async {
    final request = http.Request(method, uri);
    request.headers['Accept'] = accept;
    _applyAuth(request);
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _dispatch(request, ApiConfig.timeout, rejectStale: rejectStale);
  }

  /// Validasi origin dan pasang token. Kredensial tidak pernah dikirim ke host
  /// lain, termasuk lewat redirect.
  void _applyAuth(http.BaseRequest request) {
    final uri = request.url;
    if (uri.origin != Uri.parse(baseUrl).origin) {
      throw const ApiException('Tujuan request tidak valid.');
    }
    request.followRedirects = false;
    if (_token != null &&
        uri.path != '${ApiConfig.apiPrefix}/auth/token/' &&
        uri.path != '${ApiConfig.apiPrefix}/auth/register/') {
      request.headers['Authorization'] = 'Token $_token';
    }
  }

  Future<http.Response> _dispatch(
    http.BaseRequest request,
    Duration timeout, {
    bool rejectStale = true,
  }) async {
    final revision = _authenticationRevision;
    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(timeout);
      // Jangan menyerahkan data/error akun lama kepada sesi yang baru.
      if (rejectStale && revision != _authenticationRevision) {
        throw const ApiException(
          'Sesi telah berubah. Silakan coba lagi.',
          statusCode: 409,
          code: 'stale_session',
        );
      }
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

  /// POST multipart ke `/api/v1/<path>` berisi satu file. [onProgress]
  /// menerima nilai 0–1 sesuai banyaknya byte yang sudah terkirim.
  Future<dynamic> sendMultipart(
    String path, {
    required String field,
    required List<int> bytes,
    required String filename,
    void Function(double progress)? onProgress,
  }) async {
    final multipart = http.MultipartRequest('POST', apiUri(path))
      ..files.add(
        http.MultipartFile.fromBytes(field, bytes, filename: filename),
      );
    multipart.headers['Accept'] = 'application/json';
    _applyAuth(multipart);
    final total = multipart.contentLength;
    final body = multipart.finalize(); // juga mengisi Content-Type + boundary

    final request = http.StreamedRequest('POST', multipart.url)
      ..headers.addAll(multipart.headers)
      ..followRedirects = false
      ..contentLength = total;
    var sent = 0;
    body.listen(
      (chunk) {
        sent += chunk.length;
        request.sink.add(chunk);
        if (onProgress != null && total > 0) onProgress(sent / total);
      },
      onDone: request.sink.close,
      onError: request.sink.addError,
      cancelOnError: true,
    );
    // Upload foto bisa lama di koneksi lambat, jadi batas waktunya lebih longgar.
    final response = await _dispatch(request, ApiConfig.timeout * 4);
    return _decode(response);
  }

  dynamic _decode(
    http.Response response, {
    bool expireSession = true,
    bool updateProfileIncomplete = true,
  }) {
    final status = response.statusCode;
    if (status < 200 || status >= 300) {
      final error = ApiException.fromResponse(response);
      if (expireSession &&
          (status == 401 ||
              (status == 403 &&
                  const {
                    'not_authenticated',
                    'session_expired',
                  }.contains(error.code)))) {
        markSessionExpired(expired: isLoggedIn || _sessionExpired);
      } else if (updateProfileIncomplete && error.isProfileIncomplete) {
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

  static String _trimSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}
