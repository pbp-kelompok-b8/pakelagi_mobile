import 'package:flutter/material.dart';

import '../core/api_session.dart';
import '../profiles/screens/profile_form_page.dart';
import 'authentication_flow.dart';

/// Offers explicit recovery without replaying the failed request.
/// [onReady] must only refresh/read or navigate to a safe local destination.
/// Private drafts and destructive confirmations must not be resumed here.
bool showMemberAccessRecovery(
  BuildContext context,
  ApiSession session,
  ApiException error, {
  Future<void> Function()? onReady,
}) {
  final expired =
      session.sessionExpired &&
      (error.statusCode == 401 ||
          (error.statusCode == 403 &&
              const {
                'not_authenticated',
                'session_expired',
              }.contains(error.code)));
  final incomplete = error.isProfileIncomplete && session.isLoggedIn;
  if (!context.mounted || (!expired && !incomplete)) return false;
  final revision = session.authenticationRevision;
  var opening = false;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          expired
              ? 'Sesi berakhir. Masuk kembali untuk melanjutkan; aksi belum diulang.'
              : 'Lengkapi profil untuk melanjutkan; aksi belum diulang.',
        ),
        action: SnackBarAction(
          label: expired ? 'Masuk kembali' : 'Lengkapi profil',
          onPressed: () async {
            if (opening ||
                !context.mounted ||
                revision != session.authenticationRevision) {
              return;
            }
            opening = true;
            if (!await ensureMemberAccess(context, session) ||
                !context.mounted) {
              return;
            }
            await onReady?.call();
          },
        ),
      ),
    );
  return true;
}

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
