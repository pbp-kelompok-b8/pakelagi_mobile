/// Alamat backend Django Pakelagi.
///
/// Default ke deployment PWS. Untuk server lokal jalankan, misalnya:
/// `flutter run --dart-define=PAKELAGI_API_URL=http://10.0.2.2:8000`
/// (10.0.2.2 adalah localhost komputer dari emulator Android).
class ApiConfig {
  const ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'PAKELAGI_API_URL',
    defaultValue: 'https://david-liman-pakelagi.pws.cs.ui.ac.id',
  );

  /// Prefix semua endpoint DRF.
  static const String apiPrefix = '/api/v1';

  /// Batas waktu satu request supaya UI tidak menunggu selamanya.
  static const Duration timeout = Duration(seconds: 20);
}
