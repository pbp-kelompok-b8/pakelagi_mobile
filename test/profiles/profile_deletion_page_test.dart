import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/screens/profile_deletion_page.dart';

void main() {
  testWidgets('session change invalidates confirmation and sends no DELETE', (
    tester,
  ) async {
    var deletes = 0;
    final session = ApiSession(
      client: MockClient((request) async {
        if (request.method == 'DELETE') {
          deletes++;
          return http.Response('', 204);
        }
        return http.Response(
          '{"token":"new","account":{"id":8,"username":"baru"},"profile_complete":true}',
          200,
        );
      }),
    );
    await openPage(tester, session);
    await session.login('baru', 'sandi');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Hapus profil'), findsNothing);
    expect(deletes, 0);
    expect(session.profileComplete, isTrue);
  });

  for (final absent in [true, false]) {
    testWidgets('uncertain DELETE requires safe status check, absent=$absent', (
      tester,
    ) async {
      final methods = <String>[];
      final session = ApiSession(
        client: MockClient((request) async {
          methods.add(request.method);
          if (request.method == 'DELETE') return http.Response('', 503);
          if (absent) {
            return http.Response(
              '{"error":{"code":"profile_incomplete"}}',
              403,
            );
          }
          return http.Response(
            jsonEncode({
              'profile': {'user_id': 1, 'display_name': 'Tetap ada'},
              'account': {
                'id': 1,
                'username': 'member',
                'email': 'a@example.com',
              },
            }),
            200,
          );
        }),
      );
      addTearDown(session.dispose);
      await openPage(tester, session);
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus profil'));
      await tester.pumpAndSettle();
      expect(find.textContaining('belum dapat dipastikan'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Hapus profil'), findsNothing);
      expect(methods, ['DELETE']);
      await tester.tap(find.text('Periksa status profil'));
      await tester.pumpAndSettle();
      expect(methods, ['DELETE', 'GET']);
      if (absent) {
        expect(find.text('Hasil: true'), findsOneWidget);
      } else {
        expect(find.textContaining('Profil masih ada'), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNotNull,
        );
      }
    });
  }
  testWidgets(
    '403 including profile_incomplete stays on confirmation without onboarding',
    (tester) async {
      final session = ApiSession(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'error': {
                'code': 'profile_incomplete',
                'message': 'Lengkapi profil dahulu.',
              },
            }),
            403,
          ),
        ),
      );
      addTearDown(session.dispose);
      await openPage(tester, session);
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus profil'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Izin penghapusan ditolak'), findsOneWidget);
      expect(find.byType(ProfileDeletionPage), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
    },
  );
  testWidgets('explicit deletion is single flight and returns true on 204', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final requests = <String>[];
    final session = ApiSession(
      client: MockClient((request) {
        requests.add(request.method);
        return pending.future;
      }),
    );
    addTearDown(session.dispose);
    await openPage(tester, session);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus profil'));
    await tester.pump();
    expect(requests, ['DELETE']);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Batal'))
          .onPressed,
      isNull,
    );
    pending.complete(http.Response('', 204));
    await tester.pumpAndSettle();
    expect(find.text('Hasil: true'), findsOneWidget);
  });
  testWidgets('confirmation explains scope and cancel sends no deletion', (
    tester,
  ) async {
    final requests = <String>[];
    final session = ApiSession(
      client: MockClient((request) async {
        requests.add(request.method);
        return http.Response('', 204);
      }),
    );
    addTearDown(session.dispose);
    await openPage(tester, session);
    expect(find.textContaining('biodata'), findsOneWidget);
    expect(find.textContaining('File eksternal'), findsOneWidget);
    expect(find.textContaining('Akun, token'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    expect(find.text('Hasil: false'), findsOneWidget);
  });
}

Future<void> openPage(WidgetTester tester, ApiSession session) async {
  await tester.pumpWidget(MaterialApp(home: _Host(session)));
  await tester.tap(find.text('Buka'));
  await tester.pumpAndSettle();
}

class _Host extends StatefulWidget {
  const _Host(this.session);
  final ApiSession session;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool? result;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text('Hasil: $result'),
        TextButton(
          onPressed: () async {
            final value = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => ProfileDeletionPage(session: widget.session),
              ),
            );
            if (mounted) setState(() => result = value);
          },
          child: const Text('Buka'),
        ),
      ],
    ),
  );
}
