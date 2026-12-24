import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/entry/entry_link.dart';
import '../../../core/result/result.dart';
import '../../../shared/forms/field_rules.dart';
import '../../../shared/forms/form_feedback.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/page_title.dart';
import 'password_reset_controller.dart';

/// The password reset screen, opened by the link mailed in UI-03.
///
/// The token is the whole credential here, so the screen has nothing to do
/// without one — which is why AF-04a is a distinct state rather than a
/// validation message on the form.
class PasswordResetScreen extends ConsumerStatefulWidget {
  const PasswordResetScreen({required this.token, super.key});

  /// The token from `?token=…`, or `null` when the link carried none.
  final String? token;

  @override
  ConsumerState<PasswordResetScreen> createState() =>
      _PasswordResetScreenState();
}

class _PasswordResetScreenState extends ConsumerState<PasswordResetScreen> {
  // The token this screen was opened with. Kept here rather than read from
  // the widget on every build: once it has set a password the token start-up
  // took is forgotten, and a rebuild of the route must not take it from the
  // screen that is still showing its confirmation.
  late final String? _token = widget.token;
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void initState() {
    super.initState();
    // The controller outlives the screen, and nobody is signed in to scope it.
    // A result left by an earlier link must not stand in for this one's: the
    // form starts clean every time it is opened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.invalidate(passwordResetControllerProvider);
      }
    });
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = _token;

    if (token == null || token.isEmpty) {
      return;
    }

    // AF-04c: the confirmation must match before anything is sent.
    if (!validateAndReveal(_formKey)) {
      return;
    }

    if (ref.read(passwordResetControllerProvider) is ResetSubmitting) {
      return;
    }

    await ref
        .read(passwordResetControllerProvider.notifier)
        .submit(token: token, newPassword: _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final token = _token;
    final state = ref.watch(passwordResetControllerProvider);

    // A link token sets one password; the next visit to this screen in the
    // tab finds none.
    ref.listen<PasswordResetState>(passwordResetControllerProvider, (_, next) {
      if (next is ResetSucceeded) {
        ref.read(entryLinkProvider.notifier).forgetResetToken();
      }
    });

    return PageTitle(
      title: 'Set a new password',
      child: Scaffold(
        appBar: AppBar(title: const Text('Set a new password')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: pageInsets(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: switch (state) {
                  // AF-04a: no token, nothing to reset. The only useful action is
                  // to ask for a link that carries one.
                  _ when token == null || token.isEmpty =>
                    const _IncompleteLink(),
                  ResetSucceeded() => const _Confirmation(),
                  _ => _buildForm(context, theme, state),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    ThemeData theme,
    PasswordResetState state,
  ) {
    final submitting = state is ResetSubmitting;
    final failure = state is ResetFailed ? state.failure : null;
    final rejected = failure != null && failure.kind != FailureKind.network;

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Set a new password', style: theme.textTheme.displaySmall),
          const SizedBox(height: 8),
          Text(
            'Choose a new password for your account.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          if (failure != null) ...<Widget>[
            if (failure.kind == FailureKind.network)
              RetryBanner(onRetry: submitting ? null : _submit)
            else
              ErrorBanner(failure: failure),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _password,
            obscureText: true,
            autofillHints: const <String>[AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'New password',
              // AF-04d: a password the policy refuses is the API's answer about
              // this field, so it is marked as well as banner-ed.
              errorText: rejected ? failure.displayMessage : null,
            ),
            validator: (value) => validateNewPassword(
              value,
              emptyMessage: 'Enter a new password.',
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _confirmation,
            obscureText: true,
            autofillHints: const <String>[AutofillHints.newPassword],
            decoration: const InputDecoration(labelText: 'Confirm password'),
            onFieldSubmitted: (_) => _submit(),
            // AF-04c: mismatched entries never reach the API.
            validator: (value) =>
                value == _password.text ? null : 'The passwords do not match.',
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: submitting ? null : _submit,
              child: submitting
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Set password'),
            ),
          ),
          // AF-04b: a token the API will not accept cannot be corrected here,
          // so the way forward is a new link rather than another attempt.
          if (rejected) ...<Widget>[
            const SizedBox(height: 8),
            TextButton(
              onPressed: submitting
                  ? null
                  : () => context.go('/password-recovery'),
              child: const Text('Request a new link'),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: submitting ? null : () => context.go('/login'),
            child: const Text('Back to sign in'),
          ),
        ],
      ),
    );
  }
}

/// AF-04a — the link arrived without a token, so there is no form to show.
class _IncompleteLink extends StatelessWidget {
  const _IncompleteLink();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Icon(Icons.link_off_outlined, size: 48, color: theme.colorScheme.error),
        const SizedBox(height: 16),
        Text('This link is incomplete', style: theme.textTheme.displaySmall),
        const SizedBox(height: 8),
        Text(
          'It carries no reset token, so there is nothing to set a password '
          'against. Mail clients sometimes cut long links short — requesting a '
          'new one is the quickest way through.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => context.go('/password-recovery'),
            child: const Text('Request a new link'),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.go('/login'),
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}

/// The password was changed, and signing in is the only thing left to do.
class _Confirmation extends StatelessWidget {
  const _Confirmation();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Icon(
          Icons.lock_reset_outlined,
          size: 48,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text('Your password is set', style: theme.textTheme.displaySmall),
        const SizedBox(height: 8),
        Text(
          'Sign in with your new password to continue.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => context.go('/login'),
            child: const Text('Sign in'),
          ),
        ),
      ],
    );
  }
}
