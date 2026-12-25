import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/layout/page_layout.dart';
import '../domain/session.dart';
import 'email_verification_controller.dart';
import 'session_controller.dart';

/// Whether the prompt has been dismissed for this session.
///
/// AF-05e calls the banner dismissible, and a dismissal that a rebuild undoes
/// is not one. It lives here rather than in the widget so navigating away and
/// back does not bring the banner straight back.
final NotifierProvider<VerificationBannerDismissal, bool>
verificationBannerDismissedProvider =
    NotifierProvider<VerificationBannerDismissal, bool>(
      VerificationBannerDismissal.new,
    );

class VerificationBannerDismissal extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() {
    state = true;
  }
}

/// AF-05e — the prompt an authenticated user with an unverified address sees.
///
/// Renders nothing at all when there is nothing to say, so the caller can place
/// it unconditionally.
class VerificationBanner extends ConsumerWidget {
  const VerificationBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);

    if (session is! Authenticated || session.principal.emailVerified) {
      return const SizedBox.shrink();
    }

    if (ref.watch(verificationBannerDismissedProvider)) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final verification = ref.watch(emailVerificationControllerProvider);
    final resend = verification.resend;

    return Material(
      color: scheme.secondaryContainer,
      child: Padding(
        // The band spans the panel, and what it holds lines up with the
        // page: its start at the page inset, and its last button's label or
        // glyph ending at it, as the toolbar's actions do.
        padding: EdgeInsets.fromLTRB(
          pagePadding(context),
          BifrostSpace.s12,
          pagePadding(context) - BifrostSpace.s12,
          BifrostSpace.s12,
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.mark_email_unread_outlined,
              color: scheme.onSecondaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: switch (resend) {
                ResendSent() => Text(
                  'A new verification email is on its way.',
                  style: TextStyle(color: scheme.onSecondaryContainer),
                ),
                ResendRejected(:final failure) => Text(
                  failure.displayMessage,
                  style: TextStyle(color: scheme.onSecondaryContainer),
                ),
                _ => Text(
                  'Your email address is not verified yet.',
                  style: TextStyle(color: scheme.onSecondaryContainer),
                ),
              },
            ),
            if (resend is! ResendSent)
              TextButton(
                // AF-05f: held back while the API's wait runs.
                onPressed: resend is Resending || verification.resendPaused
                    ? null
                    : () => ref
                          .read(emailVerificationControllerProvider.notifier)
                          .resend(),
                child: const Text('Resend'),
              ),
            IconButton(
              tooltip: 'Dismiss',
              icon: const Icon(Icons.close),
              onPressed: () => ref
                  .read(verificationBannerDismissedProvider.notifier)
                  .dismiss(),
            ),
          ],
        ),
      ),
    );
  }
}
