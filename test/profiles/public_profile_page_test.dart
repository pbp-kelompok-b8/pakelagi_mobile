import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/screens/public_profile_page.dart';

Map<String, dynamic> publicData({Object? contact}) => {
  'profile': {
    'user_id': 7,
    'display_name': 'Nina',
    'bio': 'Preloved',
    'city': 'Depok',
  },
  'contact': contact,
  'account': {'email': 'jangan-tampil@example.com'},
};

void main() {
  testWidgets('nama kosong tidak merender profil atau kontak', (tester) async {
    final data = publicData(contact: {'value': 'jangan-tampil'});
    (data['profile'] as Map)['display_name'] = '   ';
    final session = ApiSession(
      client: MockClient((_) async => http.Response(jsonEncode(data), 200)),
    );
    await tester.pumpWidget(
      MaterialApp(home: PublicProfilePage(session: session, userId: 7)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profil tidak ditemukan.'), findsOneWidget);
    expect(find.text('jangan-tampil'), findsNothing);
  });

  testWidgets('404 generik dan retry memuat respons baru tanpa error mentah', (
    tester,
  ) async {
    var reads = 0;
    final session = ApiSession(
      client: MockClient((_) async {
        reads++;
        return reads == 1
            ? http.Response('<html>private traceback</html>', 404)
            : http.Response(jsonEncode(publicData()), 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: PublicProfilePage(session: session, userId: 7)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profil tidak ditemukan.'), findsOneWidget);
    expect(find.textContaining('traceback'), findsNothing);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Nina'), findsOneWidget);
    expect(reads, 2);
  });

  testWidgets(
    'telepon saja dan gambar gagal memakai fallback tanpa retry loop',
    (tester) async {
      var reads = 0;
      final session = ApiSession(
        client: MockClient((_) async {
          reads++;
          final data = publicData(contact: {'phone_number': '+628123456789'});
          (data['profile'] as Map)['avatar_url'] =
              'https://images.example.com/missing.jpg';
          return http.Response(jsonEncode(data), 200);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: PublicProfilePage(session: session, userId: 7)),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Foto profil tidak tersedia'),
        findsOneWidget,
      );
      expect(find.text('+628123456789'), findsOneWidget);
      expect(find.text('Buka kontak'), findsNothing);
      expect(find.textContaining('WhatsApp'), findsNothing);
      expect(reads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final url in [
    'https://www.instagram.com/nina/',
    'mailto:kontak@example.com',
    'javascript:alert(1)',
    'https://user:pass@example.com/',
    'http://example.com/',
  ]) {
    testWidgets('tautan kontak dibatasi: $url', (tester) async {
      Uri? opened;
      final session = ApiSession(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(
              publicData(
                contact: {'type': 'other', 'value': 'Kontak Nina', 'url': url},
              ),
            ),
            200,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PublicProfilePage(
            session: session,
            userId: 7,
            openLink: (uri) async {
              opened = uri;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final safe = url.startsWith('mailto:') || url.startsWith('https://www.');
      expect(find.text('Buka kontak'), safe ? findsOneWidget : findsNothing);
      if (safe) {
        await tester.ensureVisible(find.text('Buka kontak'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Buka kontak'));
        await tester.pumpAndSettle();
        expect(opened.toString(), url);
      }
    });
  }

  testWidgets(
    'kontak hilang segera saat hak Member berubah dan hasil lama diabaikan',
    (tester) async {
      final pending = Completer<http.Response>();
      var reads = 0;
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"t","account":{"id":1,"username":"member"},"profile_complete":true}',
              200,
            );
          }
          reads++;
          if (reads == 2) return pending.future;
          return http.Response(
            jsonEncode(
              publicData(
                contact: reads == 1
                    ? {
                        'type': 'instagram',
                        'value': 'nina.arum',
                        'phone_number': '+628123456789',
                      }
                    : null,
              ),
            ),
            200,
          );
        }),
      );
      await session.login('member', 'sandi');
      await tester.pumpWidget(
        MaterialApp(home: PublicProfilePage(session: session, userId: 7)),
      );
      await tester.pumpAndSettle();
      expect(find.text('nina.arum'), findsOneWidget);
      expect(find.text('+628123456789'), findsOneWidget);
      session.setProfileComplete(false);
      await tester.pump();
      expect(find.text('nina.arum'), findsNothing);
      session.markSessionExpired();
      await tester.pumpAndSettle();
      pending.complete(
        http.Response(
          jsonEncode(publicData(contact: {'value': 'rahasia-lama'})),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('rahasia-lama'), findsNothing);
      expect(find.text('Kontak tidak tersedia.'), findsOneWidget);
      expect(reads, 3);
    },
  );

  testWidgets('Guest membaca biodata publik tanpa data privat atau etalase', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final session = ApiSession(
      client: MockClient((r) async {
        requests.add(r);
        return http.Response(jsonEncode(publicData()), 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: PublicProfilePage(session: session, userId: 7)),
    );
    await tester.pumpAndSettle();
    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/v1/profiles/7/');
    expect(find.text('Nina'), findsOneWidget);
    expect(find.text('Preloved'), findsOneWidget);
    expect(find.text('Depok'), findsOneWidget);
    expect(find.text('Kontak tidak tersedia.'), findsOneWidget);
    expect(find.text('jangan-tampil@example.com'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.textContaining('Dijual'), findsNothing);
    expect(find.textContaining('Terjual'), findsNothing);
    expect(find.textContaining('Edit'), findsNothing);
    expect(find.bySemanticsLabel('Foto profil tidak tersedia'), findsOneWidget);
  });
}
