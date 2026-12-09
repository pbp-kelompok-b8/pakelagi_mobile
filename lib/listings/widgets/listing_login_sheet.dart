import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../account/authentication_flow.dart';

/// Adapter kompatibel untuk pemanggil lama di modul Jual dan Favorit.
/// Aksi hanya boleh dilanjutkan setelah profil lengkap.
Future<bool?> showListingLoginSheet(BuildContext context, ApiSession session) =>
    openAuthentication(context, session);
