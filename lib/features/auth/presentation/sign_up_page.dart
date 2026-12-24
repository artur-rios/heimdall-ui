import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/entry/entry_link.dart';
import '../../../core/result/result.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/page_title.dart';
import 'auth_heading.dart';
import 'sign_up_controller.dart';
import 'sign_up_form.dart';

/// Builds what goes below **Create account**: another way in.
///
/// [enabled] is false while the form submits. [invitationCode] reads the code
/// typed in the form. [onBusyChanged] is told while the other way in is in
/// flight, so the form stays off meanwhile and the two never run at once.
typedef SignUpExtraBuilder = Widget Function(
  BuildContext context, {
  required bool enabled,
  required String? Function() invitationCode,
  required ValueChanged<bool> onBusyChanged,
});

/// The page a sign-up by invitation happens on, shared by a scope's sign-up
/// (UI-43, `/sign-up`) and Heimdall's (UI-44, `/admin-sign-up`).
///
/// Reads whether [target] takes sign-ups, then offers the form, or says
/// [unavailableMessage] instead. With no [target] there is nothing to sign up
/// to, and it says so without asking the API. On success it leaves for
/// `/login`, which says the account is ready.
class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({
    required this.title,
    required this.target,
    required this.unavailableMessage,
    this.initialCode,
    this.extra,
    super.key,
  });

  /// The page's heading and tab title.
  final String title;

  /// Where the account is created, or `null` when there is nowhere to.
  final SignUpTarget? target;

  /// What the page says when [target] takes no sign-ups by invitation.
  final String unavailableMessage;

  /// The code an invitation link carried (FR-RG-16), or `null`.
  final String? initialCode;

  /// Another way in, shown below the button; none when `null`.
  final SignUpExtraBuilder? extra;

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  // The code this page was opened with. Kept here because start-up's copy is
  // forgotten as soon as it has filled the form (AF-43h), and a rebuild of the
  // route must not take it from the form now showing it.
  late final String? _initialCode = widget.initialCode;

  final _form = GlobalKey<SignUpFormState>();

  /// The other way in, below the form, is in flight.
  bool _extraBusy = false;

  void _setExtraBusy(bool busy) {
    if (mounted && busy != _extraBusy) {
      setState(() => _extraBusy = busy);
    }
  }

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

      if (widget.target case final SignUpTarget target) {
        unawaited(ref.read(signUpControllerProvider(target).notifier).open());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.target;

    return PageTitle(
      title: widget.title,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: pageInsets(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: target == null
                    ? _Unavailable(message: widget.unavailableMessage)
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

    // The account exists; signing in is what is left.
    ref.listen<SignUpState>(provider, (previous, next) {
      if (next.created && !(previous?.created ?? false)) {
        context.go('/login');
      }
    });

    return switch (state.availability) {
      SignUpAvailability.checking => const Center(
        child: Padding(
          padding: EdgeInsets.all(BifrostSpace.s24),
          child: CircularProgressIndicator(),
        ),
      ),
      SignUpAvailability.unavailable => _Unavailable(
        message: widget.unavailableMessage,
      ),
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AuthHeading(widget.title),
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
          enabled: !_extraBusy,
          failure: state.failure,
          onCheckCode: controller.checkCode,
          onSubmit: controller.submit,
          extra: widget.extra?.call(
            context,
            enabled: !state.submitting,
            invitationCode: () => _form.currentState?.invitationCode,
            onBusyChanged: _setExtraBusy,
          ),
        ),
        const SizedBox(height: 8),
        // AF-43d: an address that already has an account signs in instead.
        TextButton(
          onPressed: state.submitting || _extraBusy
              ? null
              : () => context.go('/login'),
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}

/// AF-43a, AF-44a — nothing to sign up to, or a mode that takes no
/// invitations.
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.message});

  final String message;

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
          message,
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => context.go('/login'),
            child: const Text('Back to sign in'),
          ),
        ),
      ],
    );
  }
}

/// The target's mode could not be read, so whether it takes sign-ups is not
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
