import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/main.dart';

import '../listings/fake_listing_api.dart';

void main() {
  testWidgets('ikon hati di header Beranda membuka Favorit saya', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = FakeListingApi();
    await tester.pumpWidget(MyApp(listingService: api.service));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Favorit'));
    await tester.pumpAndSettle();

    expect(find.text('Favorit saya'), findsOneWidget);
    expect(find.text('Masuk untuk melihat favorit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tab Akun punya pintasan ke Favorit', (tester) async {
    final api = FakeListingApi();
    await api.session.login('nina', 'sandi');
    await tester.pumpWidget(MyApp(listingService: api.service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Favorit'));
    await tester.tap(find.text('Favorit'));
    await tester.pumpAndSettle();

    expect(find.text('Favorit saya'), findsOneWidget);
  });

  testWidgets('login dari tab Jual memakai sesi yang sama di tab Akun', (
    tester,
  ) async {
    final api = FakeListingApi();
    await tester.pumpWidget(MyApp(listingService: api.service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'nugraha');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();

    expect(find.text('nugraha'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
    expect(api.requestsTo('/api/v1/auth/token/', 'POST'), hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
