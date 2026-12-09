import '../../core/api_session.dart';
import '../models/profile.dart';

/// Tidak menyimpan cache profil/kontak; semua request memakai sesi bersama.
class ProfileService {
  ProfileService([ApiSession? session])
    : session = session ?? ApiSession.instance;
  final ApiSession session;

  /// Hanya 204 mengonfirmasi penghapusan; tidak pernah mengulang DELETE.
  Future<void> deleteOwn() async {
    final revision = session.authenticationRevision;
    final profileRevision = session.profileRevision;
    await session.sendJson(
      'DELETE',
      'profiles/me/',
      expectedStatusCode: 204,
      updateProfileIncomplete: false,
    );
    _checkRevision(revision, profileRevision);
    session.clearProfileSummary();
  }

  /// Verifikasi aman setelah hasil DELETE tidak pasti. Tidak mengulang DELETE.
  /// `true` berarti server mengonfirmasi profil belum lengkap/telah dihapus.
  Future<bool> checkDeletionStatus() async {
    final revision = session.authenticationRevision;
    final profileRevision = session.profileRevision;
    try {
      await fetchOwn();
      return false;
    } on ApiException catch (error) {
      if (!error.isProfileIncomplete) rethrow;
      _checkRevision(revision, profileRevision);
      session.clearProfileSummary();
      return true;
    }
  }

  Future<PublicProfile> fetchPublic(int userId) async {
    final revision = session.authenticationRevision;
    final profileRevision = session.profileRevision;
    final data = await session.getJson('profiles/$userId/');
    _checkRevision(revision, profileRevision);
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
    final profileRevision = session.profileRevision;
    return _own(
      await session.getJson('profiles/me/'),
      revision,
      profileRevision,
    );
  }

  Future<OwnProfile> update(
    OwnProfile original,
    ProfileInput input, {
    bool removeAvatar = false,
    bool removeCover = false,
  }) async {
    final revision = session.authenticationRevision;
    final profileRevision = session.profileRevision;
    final data = await session.sendJson(
      'PATCH',
      'profiles/me/',
      body: input.diff(
        original,
        removeAvatar: removeAvatar,
        removeCover: removeCover,
      ),
    );
    return _own(data, revision, profileRevision);
  }

  Future<OwnProfile> onboard(ProfileInput input) async {
    final revision = session.authenticationRevision;
    final profileRevision = session.profileRevision;
    final data = await session.sendJson(
      'POST',
      'profiles/',
      body: input.toCreateJson(),
    );
    return _own(data, revision, profileRevision);
  }

  void _checkRevision(int revision, int profileRevision) {
    if (session.profileRevision != profileRevision) {
      throw const ApiException(
        'Profil telah berubah. Muat ulang profil.',
        statusCode: 409,
        code: 'stale_profile',
      );
    }
    if (session.authenticationRevision != revision) {
      throw const ApiException(
        'Sesi telah berubah. Muat ulang profil.',
        statusCode: 409,
        code: 'stale_session',
      );
    }
  }

  OwnProfile _own(dynamic data, int revision, int profileRevision) {
    _checkRevision(revision, profileRevision);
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
