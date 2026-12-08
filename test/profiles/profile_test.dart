import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/profiles/models/profile.dart';

void main() {
  test(
    'input onboarding penuh dan edit hanya field berubah termasuk aksi remove',
    () {
      const input = ProfileInput(
        displayName: ' Nina ',
        email: 'privat@example.com',
      );
      expect(input.toCreateJson(), {
        'display_name': 'Nina',
        'bio': '',
        'city': '',
        'avatar_url': '',
        'cover_url': '',
        'phone_number': '',
        'contact_type': '',
        'contact_value': '',
        'email': 'privat@example.com',
      });
      final original = OwnProfile.fromJson({
        'profile': {
          'user_id': 42,
          'display_name': 'Nina',
          'bio': 'lama',
          'avatar_url': 'https://img.test/a.jpg',
        },
        'account': {'username': 'nina', 'email': 'privat@example.com'},
      });
      expect(input.diff(original, removeAvatar: true), {
        'bio': '',
        'avatar_url': '',
        'remove_avatar': true,
      });
      expect(ProfileInput.fromProfile(original).diff(original), isEmpty);
      expect(
        ProfileInput.fromProfile(original).diff(original, removeCover: true),
        {'remove_cover': true},
      );
    },
  );

  test('profil publik menerima contact null dan kontak telepon saja', () {
    final guest = PublicProfile.fromJson({
      'profile': {'user_id': 42, 'display_name': 'Nina'},
      'contact': null,
    });
    expect(guest.contact, isNull);
    final member = PublicProfile.fromJson({
      'profile': {'user_id': 42, 'display_name': 'Nina'},
      'contact': {
        'type': null,
        'value': null,
        'url': null,
        'phone_number': '+628123456789',
      },
    });
    expect(member.contact!.type, isNull);
    expect(member.contact!.phoneNumber, '+628123456789');
    expect(member.contact!.url, isNull);
  });

  test('kontak publik tidak disimpulkan dari email akun atau field privat', () {
    final public = PublicProfile.fromJson({
      'profile': {
        'user_id': 42,
        'display_name': 'Nina',
        'contact_type': 'email',
        'contact_value': 'privat@example.com',
        'phone_number': '+628123456789',
      },
      'account': {'username': 'nina', 'email': 'privat@example.com'},
      'contact': null,
    });
    expect(public.contact, isNull);
    expect(public.profile.displayName, 'Nina');
  });

  test('profil sendiri memisahkan akun privat dan field profil opsional', () {
    final own = OwnProfile.fromJson({
      'profile': {'user_id': 42, 'display_name': 'Nina'},
      'account': {'username': 'nina', 'email': 'privat@example.com'},
    });
    expect(own.profile.userId, 42);
    expect(own.profile.displayName, 'Nina');
    expect(own.profile.coverUrl, '');
    expect(own.account.email, 'privat@example.com');
    expect(own.account.isModerator, isNull);
  });
}
