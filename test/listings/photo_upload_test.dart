import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/listing_form_page.dart';

import 'fake_listing_api.dart';

void main() {
  testWidgets('foto dari galeri diunggah lalu URL-nya mengisi image_url', (
    tester,
  ) async {
    final api = FakeListingApi();
    await api.session.login('nugraha', 'rahasia');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: ListingFormPage(
          service: api.service,
          // Foto palsu: tidak membuka galeri sungguhan.
          photoPicker: (_) async => List<int>.filled(2048, 255),
        ),
      ),
    );
    await tester.tap(find.text('Galeri'));
    await tester.pumpAndSettle();

    // Dikirim sebagai multipart ke endpoint upload.
    final upload = api.requestsTo('/api/v1/listings/photos/', 'POST').single;
    expect(upload.headers['content-type'], startsWith('multipart/form-data'));
    // URL dari server otomatis masuk ke field URL gambar.
    final urlField = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'URL gambar'),
    );
    expect(
      urlField.controller!.text,
      'https://pakelagi.test/api/v1/listings/photos/foto-1/',
    );
    expect(tester.takeException(), isNull);
  });
}
