import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/scope/scope_source.dart';
import '../domain/google_sign_in_gateway.dart';
import 'google_sign_in_control.dart';
import 'session_controller.dart';
import 'sign_up_controller.dart';
import 'sign_up_page.dart';

/// What `/sign-up` says when there is nothing to sign up to (AF-43a).
const String scopeSignUpUnavailableMessage =
    "This scope isn't accepting sign-ups by invitation.";

/// UI-43 — `/sign-up`, where a person invited to a scope creates their
/// account with the code they were sent.
///
/// The scope is the one the calling application named, read as `/login`
/// reads it. With none, or one whose mode takes no invitations, there is no
/// form.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({this.initialCode, super.key});

  /// The code an invitation link carried (FR-RG-16), or `null`.
  final String? initialCode;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  // Read once: the calling application may rewrite its scope, but this page
  // signs up to the one it was opened for.
  late final String? _scopeId = ref.read(scopeSourceProvider).read();

  @override
  Widget build(BuildContext context) {
    final offersGoogle =
        ref.watch(appConfigProvider).isGoogleSignInConfigured &&
        ref.watch(googleSignInGatewayProvider).availability !=
            GoogleSignInAvailability.unsupported;

    return SignUpPage(
      title: 'Create your account',
      target: switch (_scopeId) {
        final String scopeId => SignUpTarget.scope(scopeId),
        null => null,
      },
      unavailableMessage: scopeSignUpUnavailableMessage,
      initialCode: widget.initialCode,
      // AF-43g: the code typed above goes with Google's ID token.
      extra: offersGoogle
          ? (
              context, {
              required enabled,
              required invitationCode,
              required onBusyChanged,
            }) => GoogleSignInControl(
              enabled: enabled,
              invitationCode: invitationCode,
              onExchangingChanged: onBusyChanged,
            )
          : null,
    );
  }
}
