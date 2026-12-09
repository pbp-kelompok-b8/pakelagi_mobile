import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/models/listing.dart';
import 'package:pakelagi_mobile/listings/screens/listing_form_page.dart';

import 'fake_listing_api.dart';

void main() {
  testWidgets(
    'expired save offers login then leaves stale form without replay',
    (tester) async {
      final api = FakeListingApi(owner: true)..expireMutation = true;
      await api.session.login('first', 'password');
      final initial = ListingDetail.fromJson({
        ...api.detail(21),
        'image_url': 'https://example.test/photo.jpg',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ListingFormPage(
                        service: api.service,
                        initial: initial,
                      ),
                    ),
                  ),
                  child: const Text('Safe parent'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('Safe parent'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan perubahan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan perubahan'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk kembali'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      await tester.tap(find.text('Masuk kembali'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'first');
      await tester.enterText(find.byType(TextFormField).at(1), 'password');
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Safe parent'), findsOneWidget);
      expect(find.byType(ListingFormPage), findsNothing);
      expect(api.requestsTo('/api/v1/listings/21/', 'PATCH'), hasLength(1));
    },
  );

  testWidgets(
    'account change hides an initial private draft and prevents saving',
    (tester) async {
      final api = FakeListingApi(owner: true);
      await api.session.login('first', 'password');
      await tester.pumpWidget(
        MaterialApp(
          home: ListingFormPage(
            service: api.service,
            initial: ListingDetail.fromJson(api.detail(21)),
          ),
        ),
      );
      expect(find.text('Kemeja flanel 21'), findsOneWidget);

      await api.session.login('second', 'password');
      await tester.pumpAndSettle();

      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Kemeja flanel 21'), findsNothing);
      expect(find.text('Simpan perubahan'), findsNothing);
      expect(api.requestsTo('/api/v1/listings/21/', 'PATCH'), isEmpty);
    },
  );
}
