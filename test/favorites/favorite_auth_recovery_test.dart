import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/favorites/favorites_store.dart';
import 'package:pakelagi_mobile/favorites/models/favorite.dart';
import 'package:pakelagi_mobile/favorites/services/favorite_service.dart';
import 'package:pakelagi_mobile/favorites/widgets/favorite_note_sheet.dart';

import 'fake_favorite_api.dart';

class SwitchingFavoriteService extends FavoriteService {
  SwitchingFavoriteService(this.api) : super(api.session);
  final FakeFavoriteApi api;
  int deletes = 0;

  @override
  Future<List<Favorite>> fetchAll() async {
    await api.login(); // A fresh authentication, even for the same account.
    return [Favorite.fromJson(api.favorites.first)];
  }

  @override
  Future<void> remove(int favoriteId) async => deletes++;
}

Future<void> openNote(WidgetTester tester, FakeFavoriteApi api) async {
  await api.login();
  await api.store.refresh();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFavoriteNoteSheet(
              context,
              store: api.store,
              favorite: api.store.items.first,
            ),
            child: const Text('Open note'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open note'));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'fallback removal preserves refresh 401 for explicit recovery',
    () async {
      var deletes = 0;
      final session = ApiSession(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"t","account":{"id":7,"username":"david"},"profile_complete":true}',
              200,
            );
          }
          if (request.method == 'DELETE') deletes++;
          return http.Response('{"error":{"code":"not_authenticated"}}', 401);
        }),
      );
      await session.login('david', 'rahasia');
      await expectLater(
        FavoritesStore.of(session).toggle(100, fallback: true),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );
      expect(session.sessionExpired, isTrue);
      expect(deletes, 0);
    },
  );

  testWidgets(
    'expired authentication recovers then closes without retrying note',
    (tester) async {
      var writes = 0;
      final session = ApiSession(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/token/')) {
            return http.Response(
              jsonEncode({
                'token': 't',
                'account': {'id': 7, 'username': 'david'},
                'profile_complete': true,
              }),
              200,
            );
          }
          writes++;
          return http.Response('{"error":{"code":"not_authenticated"}}', 401);
        }),
      );
      await session.login('david', 'rahasia');
      final store = FavoritesStore.of(session);
      final api = FakeFavoriteApi();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showFavoriteNoteSheet(
                  context,
                  store: store,
                  favorite: Favorite.fromJson(api.favorites.first),
                ),
                child: const Text('Open note'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'private draft');
      await tester.tap(find.text('Simpan catatan'));
      await tester.pumpAndSettle();
      expect(find.text('Masuk kembali'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.tap(find.text('Masuk kembali'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'david');
      await tester.enterText(find.byType(TextFormField).at(1), 'rahasia');
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();
      expect(find.text('Catatan pribadi'), findsNothing);
      expect(writes, 1);
    },
  );

  testWidgets(
    'incomplete profile offers recovery; ready closes without replay',
    (tester) async {
      final api = FakeFavoriteApi();
      await openNote(tester, api);
      await tester.enterText(find.byType(TextField), 'private draft');
      api.profileComplete = false;
      await tester.tap(find.text('Simpan catatan'));
      await tester.pumpAndSettle();
      expect(find.text('Lengkapi profil'), findsOneWidget);
      expect(api.requests.where((r) => r.method == 'PATCH'), hasLength(1));
      await tester.tap(find.text('Lengkapi profil'));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      api.session.setProfileComplete(true);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Catatan pribadi'), findsNothing);
      expect(api.requests.where((r) => r.method == 'PATCH'), hasLength(1));
    },
  );

  testWidgets('new authentication clears and disables the private draft', (
    tester,
  ) async {
    final api = FakeFavoriteApi();
    await openNote(tester, api);
    await tester.enterText(find.byType(TextField), 'private draft');
    await api.login();
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(field.enabled, isFalse);
    await tester.tap(find.text('Simpan catatan'));
    await tester.pumpAndSettle();
    expect(api.requests.where((r) => r.method == 'PATCH'), isEmpty);
  });

  test(
    'toggle never deletes after authentication changes during refresh',
    () async {
      final api = FakeFavoriteApi(available: 1, sold: 0);
      await api.login();
      final service = SwitchingFavoriteService(api);
      final store = FavoritesStore(service: service);
      await expectLater(
        store.toggle(100, fallback: true),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'stale_session'),
        ),
      );
      expect(service.deletes, 0);
      expect(store.items, isEmpty);
    },
  );
}
