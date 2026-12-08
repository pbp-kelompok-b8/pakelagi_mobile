import '../../core/api_session.dart';
import '../models/profile.dart';

/// Tidak menyimpan cache profil/kontak; semua request memakai sesi bersama.
class ProfileService {
  ProfileService([ApiSession? session])
    : session = session ?? ApiSession.instance;
  final ApiSession session;

  Future<PublicProfile> fetchPublic(int userId) async {
    final revision = session.authenticationRevision;
    final data = await session.getJson('profiles/$userId/');
    _checkRevision(revision);
    try {
      return PublicProfile.fromJson(Map<String, dynamic>.from(data as Map));
    } on TypeError {
      throw const ApiException(
        'Respons profil dari server tidak valid.',
        code: 'invalid_response',
      );
    } on FormatException {
      throw const ApiException(
        'Respons profil dari server tidak valid.',
        code: 'invalid_response',
      );
    }
  }

  Future<OwnProfile> fetchOwn() async {
    final revision = session.authenticationRevision;
    return _own(await session.getJson('profiles/me/'), revision);
  }

  Future<OwnProfile> update(
    OwnProfile original,
    ProfileInput input, {
    bool removeAvatar = false,
    bool removeCover = false,
  }) async {
    final revision = session.authenticationRevision;
    final data = await session.sendJson(
      'PATCH',
      'profiles/me/',
      body: input.diff(
        original,
        removeAvatar: removeAvatar,
        removeCover: removeCover,
      ),
    );
    return _own(data, revision);
  }

  Future<OwnProfile> onboard(ProfileInput input) async {
    final revision = session.authenticationRevision;
    final data = await session.sendJson(
      'POST',
      'profiles/',
      body: input.toCreateJson(),
    );
    return _own(data, revision);
  }

  void _checkRevision(int revision) {
    if (session.authenticationRevision != revision) {
      throw const ApiException(
        'Sesi telah berubah. Muat ulang profil.',
        statusCode: 409,
        code: 'stale_session',
      );
    }
  }

  OwnProfile _own(dynamic data, int revision) {
    _checkRevision(revision);
    try {
      final own = OwnProfile.fromJson(Map<String, dynamic>.from(data as Map));
      session.updateProfileSummary(
        displayName: own.profile.displayName,
        profileComplete: own.profile.displayName.trim().isNotEmpty,
        isModerator: own.account.isModerator,
      );
      return own;
    } on TypeError {
      throw const ApiException(
        'Respons profil dari server tidak valid.',
        code: 'invalid_response',
      );
    } on FormatException {
      throw const ApiException(
        'Respons profil dari server tidak valid.',
        code: 'invalid_response',
      );
    }
  }
}
