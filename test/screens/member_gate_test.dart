import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pakelagi_mobile/screens/member_gate.dart';

import '../core/authentication_fixture.dart';

void main() {
  testWidgets(
    'aksi akun lama tidak dilanjutkan setelah akun berubah saat onboarding',
    (tester) async {
      final session = authenticatedSession(
        (_) async => http.Response('{}', 200),
      );
      await session.login('nina', 'sandi');
      session.setProfileComplete(false);
      bool? allowed;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    allowed = await ensureMemberAccess(context, session),
                child: const Text('Aksi Member'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Aksi Member'));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      await session.login('akun-baru', 'sandi');
      session.setProfileComplete(true);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(allowed, isFalse);
    },
  );
}
