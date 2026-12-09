import 'dart:async';

import 'package:pakelagi_mobile/screens/account_page.dart';

import 'package:pakelagi_mobile/screens/main_shell.dart';
import 'package:pakelagi_mobile/listings/services/listing_service.dart';
import 'package:pakelagi_mobile/profiles/services/account_deletion_recovery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/screens/account_deletion_page.dart';

class PageAdapter implements AccountDeletionAdapter {
  final pending = Completer<void>();
  int calls = 0;
  int clears = 0;
  @override
  Future<void> deleteAccount(String username, String password) {
    calls++;
    return pending.future;
  }

  @override
  void clearLocalSession() {
    clears++;
  }
}

void main() {
  testWidgets(
    'uncertain production request clears private session even after page closes',
    (tester) async {
      final pending = Completer<http.Response>();
      var deletes = 0;
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
              200,
            );
          }
          if (r.url.path.endsWith('/accounts/delete/')) {
            deletes++;
            return pending.future;
          }
          return http.Response('{"count":0}', 200);
        }),
      );
      await session.login('nina', 'sandi');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountPage(session: session, onOpenJournal: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hapus akun'));
      await tester.tap(find.text('Hapus akun'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'nina');
      await tester.enterText(find.byType(TextFormField).last, 'secret');
      final submit = find.widgetWithText(
        FilledButton,
        'Hapus akun secara permanen',
      );
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      pending.complete(http.Response('', 500));
      await tester.pumpAndSettle();
      expect(deletes, 1);
      expect(session.token, isNull);
      expect(session.account, isNull);
      expect(find.text('Akun telah dihapus.'), findsNothing);
    },
  );

  testWidgets('production token deletion clears state on 204 without logout', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final session = ApiSession(
      client: MockClient((r) async {
        requests.add(r);
        if (r.url.path.endsWith('/token/')) {
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
            200,
          );
        }
        return http.Response('', 204);
      }),
    );
    await session.login('nina', 'sandi');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(session: session, onOpenJournal: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hapus akun'));
    await tester.tap(find.text('Hapus akun'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'nina');
    await tester.enterText(find.byType(TextFormField).last, 'secret');
    final submit = find.widgetWithText(
      FilledButton,
      'Hapus akun secara permanen',
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(session.token, isNull);
    expect(session.account, isNull);
    expect(
      requests.where((r) => r.url.path.endsWith('/accounts/delete/')),
      hasLength(1),
    );
    expect(requests.where((r) => r.url.path.endsWith('/logout/')), isEmpty);
    expect(find.text('Akun telah dihapus.'), findsOneWidget);
  });

  testWidgets('401 membuka Masuk tanpa feedback penghapusan berhasil', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient(
        (_) async => http.Response(
          '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":false}',
          200,
        ),
      ),
    );
    addTearDown(session.dispose);
    await session.login('nina', 'sandi');
    final adapter = PageAdapter();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(
            session: session,
            deletionAdapter: adapter,
            onOpenJournal: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hapus akun'));
    await tester.tap(find.text('Hapus akun'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'nina');
    await tester.enterText(find.byType(TextFormField).last, 'secret');
    final submit = find.widgetWithText(
      FilledButton,
      'Hapus akun secara permanen',
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    adapter.pending.completeError(
      const ApiException('Sesi invalid.', statusCode: 401),
    );
    await tester.pumpAndSettle();
    expect(session.account, isNull);
    expect(session.token, isNull);
    expect(session.sessionExpired, isTrue);
    expect(adapter.clears, 1);
    expect(find.text('Masuk kembali'), findsOneWidget);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Akun telah dihapus.'), findsNothing);
    expect(find.text('Hapus akun secara permanen'), findsNothing);
  });

  testWidgets('submit kosong divalidasi melalui form tanpa memanggil adapter', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient(
        (_) async => http.Response(
          '{"token":"t","account":{"id":7,"username":"nina"}}',
          200,
        ),
      ),
    );
    addTearDown(session.dispose);
    await session.login('nina', 'sandi');
    final adapter = PageAdapter();
    await tester.pumpWidget(
      MaterialApp(
        home: AccountDeletionPage(session: session, adapter: adapter),
      ),
    );
    final submit = find.widgetWithText(
      FilledButton,
      'Hapus akun secara permanen',
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('Username dan kata sandi saat ini wajib diisi.'),
      findsNWidgets(2),
    );
    expect(adapter.calls, 0);
    expect(adapter.clears, 0);
    expect(session.isLoggedIn, isTrue);
  });

  testWidgets('tap ganda selama loading hanya memanggil penghapusan sekali', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient(
        (_) async => http.Response(
          '{"token":"t","account":{"id":7,"username":"nina"}}',
          200,
        ),
      ),
    );
    addTearDown(session.dispose);
    await session.login('nina', 'sandi');
    final adapter = PageAdapter();
    await tester.pumpWidget(
      MaterialApp(
        home: AccountDeletionPage(session: session, adapter: adapter),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'nina');
    await tester.enterText(find.byType(TextFormField).last, 'secret');
    final submit = find.widgetWithText(
      FilledButton,
      'Hapus akun secara permanen',
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(adapter.calls, 1);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Batal'))
          .onPressed,
      isNull,
    );
    adapter.pending.completeError(
      const ApiException('Konfirmasi ditolak.', statusCode: 400),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(session.isLoggedIn, isTrue);
  });

  for (final status in [400, 403, 429]) {
    testWidgets('gagal $status mempertahankan sesi dan membersihkan password', (
      tester,
    ) async {
      final session = ApiSession(
        client: MockClient(
          (_) async => http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"}}',
            200,
          ),
        ),
      );
      await session.login('nina', 'sandi');
      final adapter = PageAdapter();
      await tester.pumpWidget(
        MaterialApp(
          home: AccountDeletionPage(session: session, adapter: adapter),
        ),
      );
      await tester.enterText(find.byType(TextFormField).first, 'nina');
      await tester.enterText(find.byType(TextFormField).last, 'secret');
      final button = find.widgetWithText(
        FilledButton,
        'Hapus akun secara permanen',
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      adapter.pending.completeError(ApiException('secret', statusCode: status));
      await tester.pumpAndSettle();
      expect(session.isLoggedIn, isTrue);
      expect(adapter.clears, 0);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .controller
            .text,
        isEmpty,
      );
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(find.text('secret'), findsNothing);
    });
  }

  testWidgets(
    'sukses kembali ke Beranda Guest dan feedback tanpa request privat tambahan',
    (tester) async {
      final requests = <http.Request>[];
      final session = ApiSession(
        client: MockClient((r) async {
          requests.add(r);
          if (r.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":false}',
              200,
            );
          }
          return http.Response('{"count":0,"results":[]}', 200);
        }),
      );
      await session.login('nina', 'sandi');
      final adapter = PageAdapter();
      await tester.pumpWidget(
        MaterialApp(
          home: MainShell(
            listingService: ListingService(session),
            deletionAdapter: adapter,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Akun').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hapus akun'));
      await tester.tap(find.text('Hapus akun'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'nina');
      await tester.enterText(find.byType(TextFormField).last, 'secret');
      final button = find.widgetWithText(
        FilledButton,
        'Hapus akun secara permanen',
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      final before = requests.length;
      adapter.pending.complete();
      await tester.pumpAndSettle();
      expect(session.isLoggedIn, isFalse);
      expect(adapter.clears, 1);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(find.text('Akun telah dihapus.'), findsOneWidget);
      expect(requests.length, before);
    },
  );

  testWidgets(
    'hasil tidak pasti menghapus password, memblokir retry dan menawarkan masuk kembali',
    (tester) async {
      final session = ApiSession(
        client: MockClient(
          (_) async => http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"}}',
            200,
          ),
        ),
      );
      await session.login('nina', 'sandi');
      final adapter = PageAdapter();
      await tester.pumpWidget(
        MaterialApp(
          home: AccountDeletionPage(session: session, adapter: adapter),
        ),
      );
      await tester.enterText(find.byType(TextFormField).first, 'nina');
      await tester.enterText(find.byType(TextFormField).last, 'secret');
      final submit = find.widgetWithText(
        FilledButton,
        'Hapus akun secara permanen',
      );
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(adapter.calls, 1);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      adapter.pending.completeError(
        const ApiException('unsafe secret', statusCode: 500),
      );
      await tester.pumpAndSettle();
      expect(session.isLoggedIn, isFalse);
      expect(find.byType(EditableText), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Hapus akun secara permanen'),
        findsNothing,
      );
      expect(find.textContaining('Belum dapat memastikan'), findsOneWidget);
      await tester.ensureVisible(find.text('Masuk kembali'));
      await tester.tap(find.text('Masuk kembali'));
      await tester.pumpAndSettle();
      expect(session.isLoggedIn, isFalse);
      expect(adapter.clears, 1);
      expect(find.text('Masuk'), findsWidgets);
    },
  );

  testWidgets('Guest tidak dapat membuka form konfirmasi', (tester) async {
    final session = ApiSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(home: AccountDeletionPage(session: session)),
    );
    expect(find.text('Silakan masuk terlebih dahulu.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Hapus akun secara permanen'), findsNothing);
  });

  testWidgets(
    'konfirmasi menjelaskan cakupan, merahasiakan input dan tidak mengirim data',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requests = <http.Request>[];
      final session = ApiSession(
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":false}',
            200,
          );
        }),
      );
      addTearDown(session.dispose);
      await session.login('nina', 'sandi');
      await tester.pumpWidget(
        MaterialApp(home: AccountDeletionPage(session: session)),
      );
      expect(
        find.textContaining('permanen dan tidak dapat dibatalkan'),
        findsOneWidget,
      );
      expect(
        find.textContaining('berbeda dari hapus data profil'),
        findsOneWidget,
      );
      expect(find.textContaining('belum terintegrasi'), findsOneWidget);
      expect(
        find.textContaining('media eksternal tidak dijamin'),
        findsOneWidget,
      );
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));
      final password = tester.widget<TextFormField>(fields.last);
      final passwordInput = tester.widget<EditableText>(
        find.byType(EditableText).last,
      );
      expect(passwordInput.obscureText, isTrue);
      expect(passwordInput.enableSuggestions, isFalse);
      expect(passwordInput.autocorrect, isFalse);
      expect(password.restorationId, isNull);
      expect(
        password.validator!(''),
        'Username dan kata sandi saat ini wajib diisi.',
      );
      expect(
        tester.widget<TextFormField>(fields.first).validator!('  '),
        'Username dan kata sandi saat ini wajib diisi.',
      );
      await tester.enterText(fields.first, 'nina');
      await tester.enterText(fields.last, 'rahasia');
      final submit = find.widgetWithText(
        FilledButton,
        'Hapus akun secara permanen',
      );
      await tester.ensureVisible(submit);
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(requests, hasLength(1));
      expect(session.isLoggedIn, isTrue);
      await session.login('nina', 'sandi');
      await tester.pumpAndSettle();
      for (final field in tester.widgetList<EditableText>(
        find.byType(EditableText),
      )) {
        expect(field.controller.text, isEmpty);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
