import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/screens/profile_form_page.dart';
import 'package:pakelagi_mobile/profiles/screens/public_profile_page.dart';
import 'package:pakelagi_mobile/profiles/services/profile_service.dart';

http.Response ownProfile() => http.Response(
  jsonEncode({
    'profile': {
      'user_id': 7,
      'display_name': 'Nama privat lama',
      'bio': 'Bio privat lama',
      'contact_type': 'email',
      'contact_value': 'kontak@example.com',
    },
    'account': {'username': 'nina', 'email': 'privat@example.com'},
  }),
  200,
);

Future<void> login(ApiSession session) => session.login('nina', 'sandi');
http.Response authenticated() => http.Response(
  '{"token":"retained-token","account":{"id":7,"username":"nina"},"profile_complete":true}',
  200,
);

http.Response publicProfile({String? contact}) => http.Response(
  jsonEncode({
    'profile': {'user_id': 9, 'display_name': 'Penjual'},
    'contact': contact == null ? null : {'value': contact},
  }),
  200,
);

void main() {
  testWidgets(
    'deletion reloads public contacts even when already incomplete and drops stale reads',
    (tester) async {
      var reads = 0;
      final stale = Completer<http.Response>();
      final latest = Completer<http.Response>();
      final session = ApiSession(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/token/')) return authenticated();
          if (request.method == 'DELETE') return http.Response('', 204);
          reads++;
          if (reads == 1) return publicProfile(contact: 'Kontak lama');
          if (reads == 2) return stale.future;
          return latest.future;
        }),
      );
      await login(session);
      await tester.pumpWidget(
        MaterialApp(home: PublicProfilePage(session: session, userId: 9)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kontak lama'), findsOneWidget);
      session.setProfileComplete(false);
      await tester.pump();
      expect(find.text('Kontak lama'), findsNothing);
      await ProfileService(session).deleteOwn();
      await tester.pump();
      expect(reads, 3);
      latest.complete(publicProfile());
      await tester.pumpAndSettle();
      stale.complete(publicProfile(contact: 'Kontak usang'));
      await tester.pumpAndSettle();
      expect(find.text('Kontak usang'), findsNothing);
      expect(find.text('Kontak tidak tersedia.'), findsOneWidget);
    },
  );

  testWidgets('pending private read cannot restore a deleted profile', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final session = ApiSession(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/token/')) return authenticated();
        if (request.method == 'DELETE') return http.Response('', 204);
        return pending.future;
      }),
    );
    await login(session);
    await tester.pumpWidget(
      MaterialApp(home: ProfileFormPage(session: session, edit: true)),
    );
    await tester.pump();
    await ProfileService(session).deleteOwn();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    pending.complete(ownProfile());
    await tester.pumpAndSettle();
    expect(find.text('Nama privat lama'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Simpan profil'), findsNothing);
    expect(session.token, 'retained-token');
  });

  testWidgets(
    'confirmed deletion clears a mounted private draft without logging out',
    (tester) async {
      final session = ApiSession(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/token/')) return authenticated();
          if (request.method == 'DELETE') return http.Response('', 204);
          return ownProfile();
        }),
      );
      await login(session);
      final authenticationRevision = session.authenticationRevision;
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: session, edit: true)),
      );
      await tester.pumpAndSettle();
      final nameController = tester
          .widget<TextFormField>(find.byKey(const Key('display_name')))
          .controller!;
      expect(nameController.text, 'Nama privat lama');
      await tester.enterText(
        find.byKey(const Key('display_name')),
        'Draf privat',
      );

      await ProfileService(session).deleteOwn();
      expect(nameController.text, isEmpty);
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Simpan profil'), findsNothing);
      expect(find.text('Draf privat'), findsNothing);
      expect(session.authenticationRevision, authenticationRevision);
      expect(session.token, 'retained-token');
    },
  );
}
