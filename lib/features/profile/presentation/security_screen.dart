import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/files/file_saver.dart';
import '../../../core/result/result.dart';
import '../../../core/secrets/screen_security.dart';
import '../../../core/secrets/secret_clipboard.dart';
import '../../../shared/forms/form_feedback.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/qr_code.dart';
import '../../auth/domain/session.dart';
import '../../auth/domain/two_factor.dart';
import '../../auth/presentation/session_controller.dart';
import 'two_factor_controller.dart';

/// AF-09c — asks whether to leave recovery codes that are shown only once.
Future<bool> _confirmLeavingCodes(BuildContext context) => showConfirm(
  context: context,
  title: 'Leave without your recovery codes?',
  message:
      'These codes are shown once and cannot be retrieved. If you '
      'leave now you will not see them again, and you would have to '
      'generate a new set.',
  confirmLabel: 'Leave anyway',
  destructive: true,
  cancelLabel: 'Stay',
);

/// `onExit` for the security route (AF-09c), as UI-37's is for a one-time
/// secret.
///
/// On the web a browser Back, Forward or typed address is a route change that
/// neither `PopScope` nor the shell sees, so the route asks itself while codes
/// wait to be acknowledged. Leaving anyway acknowledges them, which signs the
/// person out (FR-AU-28): the command that issued them revoked the token, and
/// the screen being opened would only have its first request refused.
Future<bool> confirmLeaveWithRecoveryCodes(
  BuildContext context,
  Ref ref,
) async {
  // A session redirect always wins: the codes go with the session, and asking
  // would strand the redirect behind a dialog.
  if (ref.read(sessionControllerProvider) is! Authenticated) {
    return true;
  }

  if (ref.read(twoFactorControllerProvider) is! TwoFactorCodesIssued) {
    return true;
  }

  if (!await _confirmLeavingCodes(context)) {
    return false;
  }

  await ref.read(twoFactorControllerProvider.notifier).acknowledgeCodes();

  return true;
}

/// UI-09 — two-factor authentication and recovery codes.
class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // AF-09c: codes still waiting to be acknowledged are not thrown away by
      // a fresh read on the way back to this screen.
      if (ref.read(twoFactorControllerProvider) is! TwoFactorCodesIssued) {
        unawaited(ref.read(twoFactorControllerProvider.notifier).load());
      }
    });
  }

  TwoFactorController get _controller =>
      ref.read(twoFactorControllerProvider.notifier);

  /// AF-09c — the codes are shown once, so leaving before acknowledging them
  /// is stopped rather than merely discouraged.
  Future<bool> _mayLeave() async {
    if (ref.read(twoFactorControllerProvider) is! TwoFactorCodesIssued) {
      return true;
    }

    return _confirmLeavingCodes(context);
  }

  /// AF-09c for the navigation and sign-out: asks, and acknowledges the codes
  /// when the person chooses to leave them behind.
  ///
  /// FR-AU-28: acknowledging them signs the person out, because the command
  /// that issued them revoked the token. The sign-in screen is then where they
  /// are going, whatever they tapped, so the shell is not let go on.
  Future<bool> _confirmLeave() async {
    if (ref.read(twoFactorControllerProvider) is! TwoFactorCodesIssued) {
      return true;
    }

    if (await _mayLeave()) {
      await _controller.acknowledgeCodes();
    }

    return false;
  }

  /// Leaves for the profile, once AF-09c is satisfied. With codes waiting,
  /// leaving signs the person out instead (FR-AU-28).
  Future<void> _leave() async {
    final hadCodes =
        ref.read(twoFactorControllerProvider) is TwoFactorCodesIssued;

    if (!await _mayLeave()) {
      return;
    }

    if (hadCodes) {
      await _controller.acknowledgeCodes();

      return;
    }

    if (mounted) {
      context.go('/profile');
    }
  }

  /// FR-AU-17 — starting a setup asks for the current password first. The
  /// dialog sends it, and stays open with the refusal when there is one
  /// (AF-09f).
  Future<void> _enable(TwoFactorMethod method) => showDialog<void>(
    context: context,
    builder: (context) => _PasswordDialog(
      method: method,
      onSubmit: (password) =>
          _controller.beginSetup(method, currentPassword: password),
    ),
  );

  Future<void> _disable() async {
    final credential = await showDialog<_Credential>(
      context: context,
      builder: (context) => const _CredentialDialog(
        title: 'Turn two-factor authentication off?',
        message:
            'Your account will be protected by its password alone. '
            'Confirm with your password and a code from your second factor '
            'or one of your recovery codes.',
        confirmLabel: 'Turn off',
        requirePassword: true,
        destructive: true,
      ),
    );

    if (credential != null && mounted) {
      await _controller.disable(
        password: credential.password,
        code: credential.code,
        recoveryCode: credential.recoveryCode,
      );
    }
  }

  Future<void> _regenerate() async {
    final credential = await showDialog<_Credential>(
      context: context,
      builder: (context) => const _CredentialDialog(
        title: 'Generate new recovery codes?',
        message:
            'The codes you have now stop working immediately. The new '
            'set is shown once. Confirm with any one of the following.',
        confirmLabel: 'Generate',
        destructive: true,
      ),
    );

    if (credential != null && mounted) {
      await _controller.regenerateRecoveryCodes(
        code: credential.code,
        recoveryCode: credential.recoveryCode,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(twoFactorControllerProvider);

    return PopScope(
      // AF-09c: a system back gesture is a way off the screen too.
      canPop: state is! TwoFactorCodesIssued,
      // FR-AU-28: leaving the codes signs the person out, which takes them to
      // the sign-in screen rather than to the profile.
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await _mayLeave()) {
          await _controller.acknowledgeCodes();
        }
      },
      child: AppShell(
        currentRoute: '/profile',
        title: const Text('Security'),
        onBack: _leave,
        backTooltip: 'Back to your profile',
        confirmLeave: _confirmLeave,
        body: switch (state) {
          TwoFactorLoading() => const Center(
            child: CircularProgressIndicator(),
          ),
          // A Google User may never configure a second factor, which is a
          // fact about the account rather than something to retry.
          TwoFactorUnavailable(ineligible: true) => const CollectionEmpty(
            title: 'Not available for this account',
            message:
                'You sign in with Google, which carries its own second '
                'factor. Two-factor authentication is managed there rather '
                'than here.',
            icon: Icons.lock_person_outlined,
          ),
          TwoFactorUnavailable(:final failure) => CollectionFailed(
            failure: failure,
            onRetry: _controller.load,
          ),
          final TwoFactorCodesIssued issued => _RecoveryCodes(
            codes: issued.codes,
            regenerated: issued.regenerated,
            onAcknowledge: _controller.acknowledgeCodes,
          ),
          final TwoFactorConfirming confirming => _Confirm(
            setup: confirming.setup,
            busy: confirming.busy,
            failure: confirming.failure,
            onConfirm: _controller.confirm,
            onAbandon: _controller.abandonSetup,
          ),
          final TwoFactorSettled settled => _Settled(
            state: settled,
            onEnable: _enable,
            onDisable: _disable,
            onRegenerate: _regenerate,
          ),
        },
      ),
    );
  }
}

/// The section at rest: what is configured, and what may be done about it.
class _Settled extends StatelessWidget {
  const _Settled({
    required this.state,
    required this.onEnable,
    required this.onDisable,
    required this.onRegenerate,
  });

  final TwoFactorSettled state;
  final ValueChanged<TwoFactorMethod> onEnable;
  final VoidCallback onDisable;
  final VoidCallback onRegenerate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = state.status;

    return LayoutBuilder(
      // A reading column at the start edge; the list keeps the full
      // width, so its scroll bar stays at the page's edge.
      builder: (context, constraints) => ListView(
        padding: readingListInsets(context, constraints.maxWidth),
        children: <Widget>[
          if (state.failure case final failure?) ...<Widget>[
            // AF-09d: whatever the API refused, in its own words.
            ErrorBanner(failure: failure),
            const SizedBox(height: 16),
          ],
          Card(
            color: status.isActive
                ? theme.colorScheme.secondaryContainer
                : theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(BifrostSpace.s16),
              child: Row(
                children: <Widget>[
                  Icon(
                    status.isActive
                        ? Icons.shield_outlined
                        : Icons.shield_moon_outlined,
                    color: status.isActive
                        ? theme.colorScheme.onSecondaryContainer
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          status.isActive
                              ? 'Two-factor authentication is on'
                              : 'Two-factor authentication is off',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: status.isActive
                                ? theme.colorScheme.onSecondaryContainer
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          status.isActive
                              ? 'Signing in asks for a code from '
                                    '${_methodsSentence(status.methods)}.'
                              : 'Signing in asks only for your password.',
                          style: TextStyle(
                            color: status.isActive
                                ? theme.colorScheme.onSecondaryContainer
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (!status.isActive) ...<Widget>[
            Text('Turn it on', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Choose how you would like to receive the second factor.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            for (final method in TwoFactorMethod.values)
              Card(
                child: ListTile(
                  leading: Icon(
                    method == TwoFactorMethod.app
                        ? Icons.qr_code_2_outlined
                        : Icons.mail_outline,
                  ),
                  title: Text(method.label),
                  subtitle: Text(
                    method == TwoFactorMethod.app
                        ? 'Scan a code into an authenticator application.'
                        : 'We email you a code each time you sign in.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: state.busy ? null : () => onEnable(method),
                ),
              ),
          ] else ...<Widget>[
            Text('Recovery codes', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              status.remainingRecoveryCodes == 0
                  ? 'You have no recovery codes left. Without one you cannot '
                        'get in if your second factor is unavailable.'
                  : '${status.remainingRecoveryCodes} unused. Each one works '
                        'once, and they are the way back in if your second '
                        'factor is unavailable.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            // The API keeps no flag for a set issued before codes grew to
            // sixteen characters, so the person is told how to recognise one.
            Text(
              'Codes in the shorter XXXX-XXXX form still work, but new ones are '
              'stronger: generate a new set to replace them.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: state.busy ? null : onRegenerate,
                  icon: const Icon(Icons.password_outlined),
                  label: const Text('Generate new codes'),
                ),
                OutlinedButton.icon(
                  onPressed: state.busy ? null : onDisable,
                  icon: const Icon(Icons.shield_moon_outlined),
                  label: const Text('Turn off two-factor'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _methodsSentence(List<TwoFactorMethod> methods) {
    if (methods.isEmpty) {
      return 'your configured method';
    }

    return methods.map((method) => method.label.toLowerCase()).join(' or ');
  }
}

/// The setup waiting for its code.
class _Confirm extends StatefulWidget {
  const _Confirm({
    required this.setup,
    required this.busy,
    required this.failure,
    required this.onConfirm,
    required this.onAbandon,
  });

  final TwoFactorSetup setup;
  final bool busy;
  final Failure? failure;
  final ValueChanged<String> onConfirm;
  final VoidCallback onAbandon;

  @override
  State<_Confirm> createState() => _ConfirmState();
}

class _ConfirmState extends State<_Confirm> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (!validateAndReveal(_formKey)) {
      return;
    }

    widget.onConfirm(_code.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final setup = widget.setup;
    final uri = setup.otpAuthUri;
    final secret = setup.secret;

    final content = LayoutBuilder(
      // A reading column at the start edge; the list keeps the full
      // width, so its scroll bar stays at the page's edge.
      builder: (context, constraints) => ListView(
        padding: readingListInsets(context, constraints.maxWidth),
        children: <Widget>[
          Text(setup.method.label, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            setup.method == TwoFactorMethod.app
                ? 'Add this to your authenticator application, then enter the '
                      'code it shows.'
                : setup.emailCodeSent
                ? 'We have emailed you a code. Enter it below.'
                : 'Enter the code we sent you.',
            style: theme.textTheme.bodyMedium,
          ),
          if (setup.method == TwoFactorMethod.app) ...<Widget>[
            const SizedBox(height: 24),
            // FR-AU-18 and AF-09e: the code is offered when it can be drawn, and
            // the secret is always shown as selectable text — so a code that
            // will not render never blocks the setup.
            if (uri != null && QrCodeView.canRender(uri))
              Center(child: QrCodeView(data: uri))
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(BifrostSpace.s16),
                  child: Text(
                    'The scannable code could not be drawn. Enter the setup key '
                    'below into your authenticator application by hand instead.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (secret != null) _SelectableSecret(secret: secret),
          ],
          const SizedBox(height: 24),
          if (widget.failure case final failure?) ...<Widget>[
            // AF-09a: the code was wrong, and the setup is still alive.
            ErrorBanner(failure: failure),
            const SizedBox(height: 16),
          ],
          Form(
            key: _formKey,
            child: TextFormField(
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Code'),
              onFieldSubmitted: (_) => _submit(),
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? 'Enter the code.' : null,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: widget.busy ? null : _submit,
            child: widget.busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Confirm'),
          ),
          const SizedBox(height: 8),
          // AF-09b: leaving before confirming keeps the feature off, and the
          // pending secret goes no further than this screen.
          TextButton(
            onPressed: widget.busy ? null : widget.onAbandon,
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    // The setup key, and the code that encodes it, must not end up in a
    // screenshot or the recents thumbnail.
    return uri == null && secret == null
        ? content
        : ScreenSecurityGuard(child: content);
  }
}

/// The setup key, shown so it can be selected and typed in by hand.
class _SelectableSecret extends ConsumerWidget {
  const _SelectableSecret({required this.secret});

  final String secret;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Setup key', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Expanded(
                  child: SelectableText(
                    secret,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Copy setup key',
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: () =>
                      ref.read(secretClipboardProvider).copy(secret),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// FR-AU-28 — issuing the codes revoked this session's token, so moving on
/// from them signs the person out. They are told before they get there.
const String _signInAgain = 'Once you have saved them, you will sign in again.';

/// The recovery codes, shown exactly once.
class _RecoveryCodes extends ConsumerWidget {
  const _RecoveryCodes({
    required this.codes,
    required this.regenerated,
    required this.onAcknowledge,
  });

  final List<String> codes;
  final bool regenerated;
  final VoidCallback onAcknowledge;

  /// FR-AU-19: saves the codes as a plain text file, one per line, through the
  /// same saver as the data export. Says so either way, since a browser
  /// download shows nothing of its own on some targets.
  Future<void> _download(
    BuildContext context,
    WidgetRef ref,
    String asText,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);

    try {
      final savedTo = await ref
          .read(fileSaverProvider)
          .saveText(
            fileName: 'heimdall-recovery-codes.txt',
            contents: asText,
            mimeType: 'text/plain',
          );
      // A path where the file was written; none when a browser took it, which
      // decides for itself where it goes.
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            savedTo == null
                ? 'Recovery codes saved.'
                : 'Recovery codes saved to $savedTo.',
          ),
        ),
      );
    } on Object {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('The codes could not be saved. Copy them instead.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final asText = codes.join('\n');
    final intro = regenerated
        ? 'These replace your previous codes, which no longer work. They are '
              'shown once — save them somewhere safe now.'
        : 'Two-factor authentication is on. These codes are shown once — '
              'save them somewhere safe now. Each one works once, and they are '
              'the way back in if your second factor is unavailable.';

    return ScreenSecurityGuard(
      child: LayoutBuilder(
        // A reading column at the start edge; the list keeps the full
        // width, so its scroll bar stays at the page's edge.
        builder: (context, constraints) => ListView(
          padding: readingListInsets(context, constraints.maxWidth),
          children: <Widget>[
            Text('Your recovery codes', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('$intro $_signInAgain', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(BifrostSpace.s16),
                child: SelectableText(
                  asText,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: () =>
                      ref.read(secretClipboardProvider).copy(asText),
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copy codes'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _download(context, ref, asText),
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Download codes'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // AF-09c — the only way onward.
            FilledButton(
              onPressed: onAcknowledge,
              child: const Text('I have saved my codes'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for the current password before a setup starts (FR-AU-17), sends it
/// through [onSubmit], and closes once the setup has started.
///
/// AF-09f: a refusal — a wrong password above all — is shown here and the
/// dialog stays open, so the person retypes the password rather than choosing
/// the method again.
///
/// AF-09h: a refusal that says how long to wait — the email method's
/// account-email budget — holds **Continue** back for that long.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.method, required this.onSubmit});

  final TwoFactorMethod method;

  /// Starts the setup; answers the refusal, or `null` when it started.
  final Future<Failure?> Function(String password) onSubmit;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  Failure? _failure;

  /// Running while the API's wait does; **Continue** is disabled meanwhile.
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _password.dispose();
    super.dispose();
  }

  bool get _waiting => _wait?.isActive ?? false;

  Future<void> _submit() async {
    if (_busy || _waiting || _password.text.isEmpty) {
      return;
    }

    setState(() {
      _busy = true;
      _failure = null;
    });

    final failure = await widget.onSubmit(_password.text);

    if (!mounted) {
      return;
    }

    if (failure == null) {
      Navigator.of(context).pop();

      return;
    }

    setState(() {
      _busy = false;
      _failure = failure;
    });

    // Held to a day, never zero or less (Failure.pause).
    if (failure.pause case final Duration wait) {
      _wait?.cancel();
      _wait = Timer(wait, () {
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Turn on ${widget.method.label.toLowerCase()}?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_failure case final failure?) ...<Widget>[
            // AF-09f: the API's words, where the password is typed again.
            ErrorBanner(failure: failure),
            const SizedBox(height: 16),
          ],
          const Text('Confirm it is you with your current password.'),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            autofocus: true,
            obscureText: true,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Current password'),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        // Nothing typed is nothing to send.
        onPressed: _busy || _waiting || _password.text.isEmpty ? null : _submit,
        child: const Text('Continue'),
      ),
    ],
  );
}

/// What the disable and regenerate commands need: a second factor — a code
/// or a recovery code — and, to disable, the password as well.
class _Credential {
  const _Credential({this.password, this.code, this.recoveryCode});

  final String? password;
  final String? code;
  final String? recoveryCode;
}

/// Asks for the credentials the API requires.
///
/// The API takes a generated code or a recovery code in separate fields, so
/// which one the person supplies decides where it travels.
class _CredentialDialog extends StatefulWidget {
  const _CredentialDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.requirePassword = false,
    this.destructive = false,
  });

  final String title;
  final String message;
  final String confirmLabel;

  /// Disabling requires the password *and* a second factor (UC-39: "exactly
  /// as hard as a login"); regenerating takes only the second factor, so the
  /// password field is not offered where the API would not take it.
  final bool requirePassword;

  /// Gives the confirm button the error colours and Cancel the focus, as
  /// `showConfirm` does. None of the fields takes the focus at first, so Cancel
  /// can, and Enter pressed by reflex cancels.
  final bool destructive;

  @override
  State<_CredentialDialog> createState() => _CredentialDialogState();
}

class _CredentialDialogState extends State<_CredentialDialog> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _recoveryCode = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    _recoveryCode.dispose();
    super.dispose();
  }

  /// What was filled in, or `null` while something the API requires is
  /// missing. One second factor is sent: a code when one was typed, otherwise
  /// the recovery code.
  _Credential? get _credential {
    final password = widget.requirePassword ? _password.text : null;

    if (password != null && password.isEmpty) {
      return null;
    }

    if (_code.text.trim().isNotEmpty) {
      return _Credential(password: password, code: _code.text.trim());
    }

    if (_recoveryCode.text.trim().isNotEmpty) {
      return _Credential(
        password: password,
        recoveryCode: _recoveryCode.text.trim(),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final credential = _credential;

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(widget.message),
            const SizedBox(height: 16),
            if (widget.requirePassword) ...<Widget>[
              TextField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Code from your second factor',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            // Sixteen characters, or eight for an older code, sent as typed:
            // the API reads it in any case, with or without hyphens or spaces.
            TextField(
              controller: _recoveryCode,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Recovery code'),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          autofocus: widget.destructive,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: confirmButtonStyle(context, widget.destructive),
          // Nothing filled in is nothing to send, so the control says so by
          // staying disabled rather than by letting the API refuse an empty
          // command.
          onPressed: credential == null
              ? null
              : () => Navigator.of(context).pop(credential),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
