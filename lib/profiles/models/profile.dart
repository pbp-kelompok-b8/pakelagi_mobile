/// Nilai form; validasi/normalisasi kontak dan nomor tetap otoritas Django.
class ProfileInput {
  const ProfileInput({
    required this.displayName,
    this.bio = '',
    this.city = '',
    this.avatarUrl = '',
    this.coverUrl = '',
    this.phoneNumber = '',
    this.contactType = '',
    this.contactValue = '',
    this.email = '',
  });
  factory ProfileInput.fromProfile(OwnProfile own) => ProfileInput(
    displayName: own.profile.displayName,
    bio: own.profile.bio,
    city: own.profile.city,
    avatarUrl: own.profile.avatarUrl,
    coverUrl: own.profile.coverUrl,
    phoneNumber: own.phoneNumber,
    contactType: own.contactType,
    contactValue: own.contactValue,
    email: own.account.email,
  );
  final String displayName,
      bio,
      city,
      avatarUrl,
      coverUrl,
      phoneNumber,
      contactType,
      contactValue,
      email;

  Map<String, Object?> toCreateJson() => {
    'display_name': displayName.trim(),
    'bio': bio,
    'city': city,
    'avatar_url': avatarUrl,
    'cover_url': coverUrl,
    'phone_number': phoneNumber,
    'contact_type': contactType,
    'contact_value': contactValue,
    'email': email,
  };

  Map<String, Object?> diff(
    OwnProfile original, {
    bool removeAvatar = false,
    bool removeCover = false,
  }) {
    final before = ProfileInput.fromProfile(original).toCreateJson();
    return {
      for (final entry in toCreateJson().entries)
        if (entry.value != before[entry.key]) entry.key: entry.value,
      if (removeAvatar) 'remove_avatar': true,
      if (removeCover) 'remove_cover': true,
    };
  }
}

class ProfileContact {
  const ProfileContact({
    this.type,
    this.value,
    this.url,
    this.phoneNumber = '',
  });
  factory ProfileContact.fromJson(Map<String, dynamic> json) => ProfileContact(
    type: json['type'] as String?,
    value: json['value'] as String?,
    url: json['url'] as String?,
    phoneNumber: json['phone_number'] as String? ?? '',
  );
  final String? type;
  final String? value;
  final String? url;
  final String phoneNumber;
}

/// Tidak membawa email akun; kontak hanya berasal dari response saat ini.
class PublicProfile {
  const PublicProfile({required this.profile, this.contact});
  factory PublicProfile.fromJson(Map<String, dynamic> json) => PublicProfile(
    profile: Profile.fromJson(
      Map<String, dynamic>.from(json['profile'] as Map),
    ),
    contact: json['contact'] == null
        ? null
        : ProfileContact.fromJson(
            Map<String, dynamic>.from(json['contact'] as Map),
          ),
  );
  final Profile profile;
  final ProfileContact? contact;
}

/// Identitas publik, tanpa atribut akun maupun kontak privat.
class Profile {
  const Profile({
    required this.userId,
    required this.displayName,
    this.bio = '',
    this.city = '',
    this.avatarUrl = '',
    this.coverUrl = '',
  });
  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    userId: (json['user_id'] as num).toInt(),
    displayName: json['display_name'] as String,
    bio: json['bio'] as String? ?? '',
    city: json['city'] as String? ?? '',
    avatarUrl: json['avatar_url'] as String? ?? '',
    coverUrl: json['cover_url'] as String? ?? '',
  );
  final int userId;
  final String displayName;
  final String bio;
  final String city;
  final String avatarUrl;
  final String coverUrl;
}

class ProfileAccount {
  const ProfileAccount({
    required this.username,
    required this.email,
    this.isModerator,
    this.isStaff = false,
    this.isSuperuser = false,
  });
  factory ProfileAccount.fromJson(Map<String, dynamic> json) => ProfileAccount(
    username: json['username'] as String,
    email: json['email'] as String? ?? '',
    isModerator: json['is_superuser'] as bool? ?? json['is_moderator'] as bool?,
    isStaff: json['is_staff'] == true,
    isSuperuser: json['is_superuser'] == true,
  );
  final String username;
  final String email;
  final bool? isModerator;
  final bool isStaff;
  final bool isSuperuser;
}

class OwnProfile {
  const OwnProfile({
    required this.profile,
    required this.account,
    this.phoneNumber = '',
    this.contactType = '',
    this.contactValue = '',
    this.createdAt,
    this.updatedAt,
  });
  factory OwnProfile.fromJson(Map<String, dynamic> json) {
    final raw = Map<String, dynamic>.from(json['profile'] as Map);
    return OwnProfile(
      profile: Profile.fromJson(raw),
      account: ProfileAccount.fromJson(
        Map<String, dynamic>.from(json['account'] as Map),
      ),
      phoneNumber: raw['phone_number'] as String? ?? '',
      contactType: raw['contact_type'] as String? ?? '',
      contactValue: raw['contact_value'] as String? ?? '',
      createdAt: DateTime.tryParse(raw['created_at'] as String? ?? ''),
      updatedAt: DateTime.tryParse(raw['updated_at'] as String? ?? ''),
    );
  }
  final Profile profile;
  final ProfileAccount account;
  final String phoneNumber;
  final String contactType;
  final String contactValue;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}
