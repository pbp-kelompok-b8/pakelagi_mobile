import 'package:flutter/material.dart';

import '../core/api_session.dart';
import '../profiles/screens/profile_form_page.dart';
import 'authentication_flow.dart';

/// Returns permission to resume a local action, never a server-provided URL.
/// Cancellation or disposal of the originating context does not resume it.
Future<bool> ensureMemberAccess(
  BuildContext context,
  ApiSession session,
) async {
  if (!context.mounted) return false;
  if (!session.isLoggedIn) {
    final ready = await openAuthentication(context, session);
    return context.mounted &&
        ready == true &&
        session.isLoggedIn &&
        session.profileComplete;
  }
  if (!session.profileComplete) {
    final revision = session.authenticationRevision;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ProfileFormPage(session: session)),
    );
    return context.mounted &&
        revision == session.authenticationRevision &&
        session.isLoggedIn &&
        session.profileComplete;
  }
  return true;
}
