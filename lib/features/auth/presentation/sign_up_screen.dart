import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/entry/entry_link.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/result/result.dart';
import '../../../core/scope/scope_source.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/page_title.dart';
import '../domain/google_sign_in_gateway.dart';
import 'google_sign_in_control.dart';
import 'session_controller.dart';
import 'sign_up_controller.dart';
import 'sign_up_form.dart';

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

  // The code this page was opened with. Kept here because start-up's copy is
  // forgotten as soon as it has filled the form (AF-43h), and a rebuild of the
  // route must not take it from the form now showing it.
  late final String? _initialCode = widget.initialCode;

  final _form = GlobalKey<SignUpFormState>();

  SignUpTarget? get _target => switch (_scopeId) {
    final String scopeId => SignUpTarget.scope(scopeId),
    null => null,
  };

  @override
  void initState() {
    super.initState();

    // The controller outlives the page, and nobody is signed in to scope it:
    // each visit reads the mode again and starts from a clean form.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      ref.read(entryLinkProvider.notifier).forgetInvitationCode();

      if (_target case final SignUpTarget target) {
        unawaited(ref.read(signUpControllerProvider(target).notifier).open());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;

    return PageTitle(
      title: 'Create your account',
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: target == null
                    ? const _Unavailable()
                    : _buildFor(context, target),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFor(BuildContext context, SignUpTarget target) {
    final provider = signUpControllerProvider(target);
    final state = ref.watch(provider);

    // Step 5: the account exists; signing in is what is left.
    ref.listen<SignUpState>(provider, (previous, next) {
      if (next.created && !(previous?.created ?? false)) {
        context.go('/login');
      }
    });

    return switch (state.availability) {
      SignUpAvailability.checking => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      ),
      SignUpAvailability.unavailable => const _Unavailable(),
      SignUpAvailability.unreadable => _Unreadable(
        failure: state.modeFailure,
        onRetry: () => ref.read(provider.notifier).open(),
      ),
      SignUpAvailability.open => _buildForm(context, target, state),
    };
  }

  Widget _buildForm(
    BuildContext context,
    SignUpTarget target,
    SignUpState state,
  ) {
    final theme = Theme.of(context);
    final controller = ref.read(signUpControllerProvider(target).notifier);
    final offersGoogle =
        ref.watch(appConfigProvider).isGoogleSignInConfigured &&
        ref.watch(googleSignInGatewayProvider).availability !=
            GoogleSignInAvailability.unsupported;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Create your account', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          'Use the invitation code you were sent.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        SignUpForm(
          key: _form,
          initialCode: _initialCode,
          busy: state.submitting,
          failure: state.failure,
          onCheckCode: controller.checkCode,
          onSubmit: controller.submit,
          // AF-43g: the code typed above goes with Google's ID token.
          extra: offersGoogle
              ? GoogleSignInControl(
                  enabled: !state.submitting,
                  invitationCode: () => _form.currentState?.invitationCode,
                )
              : null,
        ),
        const SizedBox(height: 8),
        // AF-43d: an address that already has an account signs in instead.
        TextButton(
          onPressed: state.submitting ? null : () => context.go('/login'),
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}

/// AF-43a — no scope, or one whose mode takes no invitations.
class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Icon(
          Icons.person_off_outlined,
          size: 48,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 16),
        Text(
          scopeSignUpUnavailableMessage,
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.go('/login'),
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}

/// The scope's mode could not be read, so whether it takes sign-ups is not
/// known.
class _Unreadable extends StatelessWidget {
  const _Unreadable({required this.failure, required this.onRetry});

  final Failure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (failure == null || failure.kind == FailureKind.network)
          RetryBanner(onRetry: onRetry)
        else ...<Widget>[
          ErrorBanner(failure: failure),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.go('/login'),
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}
