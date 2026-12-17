import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/forms/edit_mode.dart';
import '../../../shared/forms/form_feedback.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/breakpoints.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/notice.dart';
import '../../google_users/domain/google_user_repository.dart';
import '../../registration/domain/registration_mode.dart';
import '../domain/email_link.dart';
import '../domain/email_sender.dart';
import '../domain/scope.dart';
import 'scope_changes.dart';
import 'scope_sign_in_settings_controller.dart';

/// The one-line state of a scope's ways in, for the scope detail's link to
/// UI-31: the registration mode reads as its label (UI-41).
String signInSettingsSummary(Scope scope) => <String>[
  scope.googleSignInEnabled ? 'Google on' : 'Google off',
  scope.registrationMode.label,
  scope.hasCustomEmailLinks ? 'Custom email links' : 'Default email links',
].join(' · ');

/// AF-41b — why Google Sign-In cannot be turned on: the API's own words.
const String _googleBlockedByClosedReason =
    "Open the scope's registration before enabling Google sign-in.";

/// AF-41a — why the scope cannot be closed: the API's own words.
const String _closedBlockedByGoogleReason =
    'Turn off Google sign-in before closing registration.';

/// UI-31 and UI-41 — how people get into one scope: Google Sign-In, its
/// registration mode, and where its emails send them.
class ScopeSignInSettingsScreen extends ConsumerStatefulWidget {
  const ScopeSignInSettingsScreen({required this.scopeId, super.key});

  final String scopeId;

  @override
  ConsumerState<ScopeSignInSettingsScreen> createState() =>
      _ScopeSignInSettingsScreenState();
}

class _ScopeSignInSettingsScreenState
    extends ConsumerState<ScopeSignInSettingsScreen> {
  var _formKey = GlobalKey<FormState>();
  final _verification = TextEditingController();
  final _reset = TextEditingController();
  final _invitation = TextEditingController();
  final _senderAddress = TextEditingController();
  final _senderName = TextEditingController();

  /// The record the fields were last seeded from.
  Scope? _seeded;

  /// Whether the person has asked to change the links.
  bool _editing = false;

  ScopeSignInSettingsController get _controller =>
      ref.read(scopeSignInSettingsControllerProvider(widget.scopeId).notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _verification.dispose();
    _reset.dispose();
    _invitation.dispose();
    _senderAddress.dispose();
    _senderName.dispose();
    super.dispose();
  }

  /// Copies a freshly read or freshly saved record into the fields.
  ///
  /// AF-31d and AF-31i: a refused or failed save leaves the scope as it was,
  /// and a toggle elsewhere on the screen replaces it with one whose links are
  /// the same; neither may overwrite what the person is typing.
  void _seed(Scope scope) {
    if (identical(_seeded, scope)) {
      return;
    }

    final previous = _seeded;
    _seeded = scope;

    final linksChanged =
        previous == null ||
        previous.emailVerificationUrl != scope.emailVerificationUrl ||
        previous.passwordResetUrl != scope.passwordResetUrl ||
        previous.registrationInvitationUrl != scope.registrationInvitationUrl ||
        previous.emailSenderAddress != scope.emailSenderAddress ||
        previous.emailSenderName != scope.emailSenderName;

    if (!_editing || linksChanged) {
      _restore(scope);
    }
  }

  void _restore(Scope scope) {
    _verification.text = scope.emailVerificationUrl ?? '';
    _reset.text = scope.passwordResetUrl ?? '';
    _invitation.text = scope.registrationInvitationUrl ?? '';
    _senderAddress.text = scope.emailSenderAddress ?? '';
    _senderName.text = scope.emailSenderName ?? '';
  }

  void _startEditing() {
    _controller.acknowledgeLinks();
    setState(() => _editing = true);
  }

  /// Puts back what the API holds and leaves edit mode, dropping any refusal
  /// along with the edit it was about.
  void _cancelEditing() {
    _controller.acknowledgeLinks();
    setState(() {
      _editing = false;
      // A fresh key forgets the fields' validation messages too.
      _formKey = GlobalKey<FormState>();

      if (_seeded case final scope?) {
        _restore(scope);
      }
    });
  }

  /// Leaving with unsaved changes asks first (`AppShell`).
  bool get _hasUnsavedEdit {
    final seeded = _seeded;

    return _editing && seeded != null && _differsFrom(seeded);
  }

  // Whitespace alone is not a change: values are compared as they would be
  // sent.
  bool _differsFrom(Scope scope) =>
      normalizeEmailLink(_verification.text) != scope.emailVerificationUrl ||
      normalizeEmailLink(_reset.text) != scope.passwordResetUrl ||
      normalizeEmailLink(_invitation.text) != scope.registrationInvitationUrl ||
      normalizeEmailLink(_senderAddress.text) != scope.emailSenderAddress ||
      normalizeEmailLink(_senderName.text) != scope.emailSenderName;

  Future<void> _save() async {
    if (!validateAndReveal(_formKey)) {
      return; // AF-31e
    }

    await _controller.saveEmailLinks(
      emailVerificationUrl: _verification.text,
      passwordResetUrl: _reset.text,
      registrationInvitationUrl: _invitation.text,
      senderAddress: _senderAddress.text,
      senderName: _senderName.text,
    );
  }

  /// UI-15, moved here unchanged — including AF-15b's count-aware warning.
  Future<void> _toggleGoogleSignIn(bool enabled) async {
    if (!enabled) {
      final count = await ref
          .read(googleUserRepositoryProvider)
          .countIn(widget.scopeId);
      final present = count.valueOrNull;

      if (!mounted) {
        return;
      }

      if (present == null || present > 0) {
        final confirmed = await showConfirm(
          context: context,
          title: 'Turn Google Sign-In off?',
          message: present == null
              ? 'Any Google accounts already in this scope will no longer be '
                    'able to sign in.'
              : present == 1
              ? 'The 1 Google account already in this scope will no longer be '
                    'able to sign in.'
              : 'The $present Google accounts already in this scope will no '
                    'longer be able to sign in.',
          confirmLabel: 'Turn off',
          destructive: true,
        );

        if (!confirmed || !mounted) {
          return;
        }
      }
    }

    await _controller.setGoogleSignIn(enabled);
  }

  /// UI-41 step 2 (ruling P9) — a change asks first when it takes something
  /// away, and says what: leaving a mode that opens self-registration strands
  /// the sign-ups not yet confirmed (AF-31g); leaving one that accepts
  /// invitations stops the pending ones, which the API keeps but refuses. A
  /// change that also opens self-registration with no verification link asks
  /// AF-31f's question, with the loss ahead of it, in one dialog. Anything
  /// else sends at once, and a cancelled dialog sends nothing (AF-41d).
  Future<void> _chooseMode(Scope scope, RegistrationMode mode) async {
    final from = scope.registrationMode;

    if (mode == from) {
      return;
    }

    final strandsSignUps =
        from.opensSelfRegistration && !mode.opensSelfRegistration;
    final stopsInvitations =
        from.acceptsInvitations && !mode.acceptsInvitations;
    final losses = <String>[
      if (mode == RegistrationMode.closed)
        'New sign-ups will be refused.'
      else if (strandsSignUps)
        'Self-registration will close: only people with an invitation code '
            'can sign up.',
      if (strandsSignUps)
        'People who have signed up but have not yet followed the link in '
            'their email will not be able to finish, and will need to sign '
            'up again once it reopens.',
      if (stopsInvitations)
        'Pending invitations stop working until invitations are accepted '
            'again.',
    ];
    final opensWithoutLink =
        mode.opensSelfRegistration &&
        !from.opensSelfRegistration &&
        scope.emailVerificationUrl == null;

    if (opensWithoutLink) {
      final confirmed = await showConfirm(
        context: context,
        title: 'Open self-registration?',
        message: <String>[
          ...losses,
          "Sign-up confirmation emails will link to Heimdall's default "
              "page, not your application's. Open self-registration anyway?",
        ].join(' '),
        confirmLabel: 'Open',
      );

      if (!confirmed || !mounted) {
        return;
      }
    } else if (strandsSignUps || stopsInvitations) {
      final closing = mode == RegistrationMode.closed;
      final confirmed = await showConfirm(
        context: context,
        title: closing ? 'Close registration?' : 'Change registration?',
        message: losses.join(' '),
        confirmLabel: closing ? 'Close' : 'Change',
      );

      if (!confirmed || !mounted) {
        return;
      }
    }

    await _controller.setRegistrationMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      scopeSignInSettingsControllerProvider(widget.scopeId),
    );

    // A save that went through ends the edit, as on the scope detail.
    ref.listen<SignInSettingsState>(
      scopeSignInSettingsControllerProvider(widget.scopeId),
      (previous, next) {
        if (previous is SignInSettingsLoaded &&
            previous.inFlight == SignInSettingsAction.emailLinks &&
            next is SignInSettingsLoaded &&
            next.linksSaved) {
          setState(() => _editing = false);
        }
      },
    );

    return AppShell(
      currentRoute: '/scopes',
      backRoute: '/scopes/${widget.scopeId}',
      backTooltip: 'Back to the scope',
      title: const Text('Sign-in & sign-up'),
      hasUnsavedChanges: () => _hasUnsavedEdit,
      body: switch (state) {
        SignInSettingsLoading() => const Center(
          child: CircularProgressIndicator(),
        ),
        // AF-31a — the same panels the scope detail shows.
        SignInSettingsUnavailable(isNotFound: true) => CollectionEmpty(
          title: 'Scope not found',
          message:
              'There is no scope with that identifier. It may have been '
              'permanently deleted.',
          icon: Icons.search_off_outlined,
          actionLabel: 'Back to scopes',
          onAction: () => context.go('/scopes'),
        ),
        SignInSettingsUnavailable(isForbidden: true) => CollectionEmpty(
          title: 'Not available for your role',
          message:
              'This scope is not one you administer. Nothing is wrong '
              'with your session.',
          icon: Icons.lock_person_outlined,
          actionLabel: 'Back to scopes',
          onAction: () => context.go('/scopes'),
        ),
        // AF-31h
        SignInSettingsUnavailable(:final failure) => CollectionFailed(
          failure: failure,
          onRetry: _controller.load,
        ),
        final SignInSettingsLoaded loaded => _settings(loaded),
      },
    );
  }

  Widget _settings(SignInSettingsLoaded state) {
    final theme = Theme.of(context);
    _seed(state.scope);
    final scope = state.scope;
    final mayChange = scopeOffersChangesTo(ref, scope);
    // A suspended scope refuses every change, so the switches lock as a
    // deleted scope's do.
    final locked = state.isBusy || state.isReadOnly || !mayChange;
    final editing = _editing && !state.isReadOnly && mayChange;
    final editingSender = editing && maySetScopeSender(ref);
    // While the person edits the links, say why the sender stays locked.
    final senderLocked = editing && !editingSender
        ? 'Only a System Admin can change it.'
        : null;
    // FR-RG-05: Google Sign-In and a Closed scope exclude each other. Only the
    // change into the conflict is held back, so neither control can trap a
    // scope in it.
    final googleBlocked =
        scope.registrationMode == RegistrationMode.closed &&
        !scope.googleSignInEnabled;
    final closedBlocked =
        scope.googleSignInEnabled &&
        scope.registrationMode != RegistrationMode.closed;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SuspendedScopeNotice(scopeId: scope.id, scope: scope),
              // AF-31b — everything below is read-only because of it.
              if (state.isReadOnly) ...<Widget>[
                const Notice(
                  'This scope is deleted. Its settings are shown for reference '
                  'and cannot be changed.',
                  icon: Icons.delete_outline,
                  isError: true,
                ),
                const SizedBox(height: 16),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Ways in', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Google Sign-In'),
                        subtitle: Text(
                          scope.googleSignInEnabled
                              ? 'People may sign in to this scope with Google.'
                              : googleBlocked
                              ? _googleBlockedByClosedReason
                              : 'Google sign-in is off for this scope.',
                        ),
                        value: scope.googleSignInEnabled,
                        // AF-15c: disabled while a request is outstanding;
                        // AF-41b: and while the scope is Closed.
                        onChanged: locked || googleBlocked
                            ? null
                            : _toggleGoogleSignIn,
                      ),
                      // AF-15a: the API's own strings, as returned.
                      if (state.googleSignInFailure
                          case final refusal?) ...<Widget>[
                        const SizedBox(height: 8),
                        ErrorBanner(failure: refusal),
                      ],
                      const SizedBox(height: 16),
                      Text('Registration', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      _RegistrationModeChoice(
                        selected: scope.registrationMode,
                        closedBlocked: closedBlocked,
                        onChosen: locked
                            ? null
                            : (mode) => _chooseMode(scope, mode),
                      ),
                      // AF-41a
                      if (closedBlocked) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          _closedBlockedByGoogleReason,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      // AF-41c and AF-41e: the API's own strings.
                      if (state.registrationModeFailure
                          case final refusal?) ...<Widget>[
                        const SizedBox(height: 8),
                        ErrorBanner(failure: refusal),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Form(
                key: _formKey,
                onChanged: () => setState(() {}),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_bannerFailure(state.linksFailure)
                        case final Failure failure) ...<Widget>[
                      // AF-31i: a transport failure can be tried again;
                      // AF-31d: a refusal carries the API's own strings.
                      if (failure.kind == FailureKind.network)
                        RetryBanner(
                          onRetry:
                              state.inFlight == SignInSettingsAction.emailLinks
                              ? null
                              : _save,
                        )
                      else
                        ErrorBanner(failure: failure),
                      const SizedBox(height: 16),
                    ],
                    if (state.linksSaved) ...<Widget>[
                      const Notice('Saved.'),
                      const SizedBox(height: 16),
                    ],
                    EditableSection(
                      title: 'Email links',
                      editing: editing,
                      mayEdit: !state.isReadOnly && mayChange,
                      saving: state.inFlight == SignInSettingsAction.emailLinks,
                      canSave: _differsFrom(scope) && !state.isBusy,
                      onEdit: _startEditing,
                      onCancel: _cancelEditing,
                      onSave: _save,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TextFormField(
                            controller: _verification,
                            readOnly: !editing,
                            maxLength: emailLinkMaxLength,
                            maxLengthEnforcement: MaxLengthEnforcement.none,
                            keyboardType: TextInputType.url,
                            decoration: recordFieldDecoration(
                              context,
                              label: 'Verification link',
                              editing: editing,
                              helperText:
                                  'Sign-up confirmation and email '
                                  "verification. Leave empty to use Heimdall's "
                                  'default.',
                            ).copyWith(helperMaxLines: 3),
                            validator: validateEmailLink,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _reset,
                            readOnly: !editing,
                            maxLength: emailLinkMaxLength,
                            maxLengthEnforcement: MaxLengthEnforcement.none,
                            keyboardType: TextInputType.url,
                            decoration: recordFieldDecoration(
                              context,
                              label: 'Password-reset link',
                              editing: editing,
                              helperText:
                                  "Password recovery. Leave empty to use Heimdall's "
                                  'default.',
                            ).copyWith(helperMaxLines: 3),
                            validator: validateEmailLink,
                          ),
                          const SizedBox(height: 16),
                          // FR-RG-06
                          TextFormField(
                            controller: _invitation,
                            readOnly: !editing,
                            maxLength: emailLinkMaxLength,
                            maxLengthEnforcement: MaxLengthEnforcement.none,
                            keyboardType: TextInputType.url,
                            decoration: recordFieldDecoration(
                              context,
                              label: 'Invitation link',
                              editing: editing,
                              helperText:
                                  "Invitation emails. Leave empty to use Heimdall's "
                                  'default.',
                            ).copyWith(helperMaxLines: 3),
                            validator: validateEmailLink,
                          ),
                          const SizedBox(height: 16),
                          // FR-SR-16
                          TextFormField(
                            controller: _senderAddress,
                            readOnly: !editingSender,
                            maxLength: senderAddressMaxLength,
                            maxLengthEnforcement: MaxLengthEnforcement.none,
                            keyboardType: TextInputType.emailAddress,
                            decoration:
                                recordFieldDecoration(
                                  context,
                                  label: 'Sender address',
                                  editing: editingSender,
                                  helperText: _senderHelp,
                                ).copyWith(
                                  helperText: senderLocked,
                                  helperMaxLines: 3,
                                  // The API's refusal of the address belongs to
                                  // the field it is about.
                                  errorText: _senderRefusal(state.linksFailure),
                                  errorMaxLines: 3,
                                ),
                            validator: validateSenderAddress,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _senderName,
                            readOnly: !editingSender,
                            maxLength: senderNameMaxLength,
                            maxLengthEnforcement: MaxLengthEnforcement.none,
                            decoration:
                                recordFieldDecoration(
                                  context,
                                  label: 'Sender name',
                                  editing: editingSender,
                                  helperText: _senderHelp,
                                ).copyWith(
                                  helperText: senderLocked,
                                  helperMaxLines: 3,
                                ),
                            validator: validateSenderName,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// UI-41 step 1 — the four registration modes as one choice: a segmented
/// control, each segment described in its tooltip and the chosen one's
/// description beneath, when medium or expanded; a list of radio options,
/// each with its description, when compact.
class _RegistrationModeChoice extends StatelessWidget {
  const _RegistrationModeChoice({
    required this.selected,
    required this.closedBlocked,
    required this.onChosen,
  });

  /// The mode the API last confirmed.
  final RegistrationMode selected;

  /// AF-41a — Closed may not be chosen while Google Sign-In is on.
  final bool closedBlocked;

  /// `null` while nothing may be chosen: a request is outstanding, or the
  /// scope is read-only.
  final ValueChanged<RegistrationMode>? onChosen;

  bool _enabled(RegistrationMode mode) =>
      onChosen != null && !(closedBlocked && mode == RegistrationMode.closed);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chosen = onChosen;

    if (context.breakpoint == Breakpoint.compact) {
      return RadioGroup<RegistrationMode>(
        groupValue: selected,
        onChanged: (mode) {
          if (mode != null && chosen != null) {
            chosen(mode);
          }
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final mode in RegistrationMode.values)
              RadioListTile<RegistrationMode>(
                value: mode,
                enabled: _enabled(mode),
                contentPadding: EdgeInsets.zero,
                title: Text(mode.label),
                subtitle: Text(mode.description),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SegmentedButton<RegistrationMode>(
          segments: <ButtonSegment<RegistrationMode>>[
            for (final mode in RegistrationMode.values)
              ButtonSegment<RegistrationMode>(
                value: mode,
                label: Text(mode.label),
                tooltip: mode.description,
                enabled: _enabled(mode),
              ),
          ],
          selected: <RegistrationMode>{selected},
          showSelectedIcon: false,
          onSelectionChanged: chosen == null
              ? null
              : (selection) => chosen(selection.single),
        ),
        const SizedBox(height: 8),
        Text(selected.description, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

const _senderHelp =
    "Who your users see as the sender of these emails. Empty: Heimdall's.";

/// The API's answer when Hermes does not list the address for Heimdall.
const _senderNotListed = 'Heimdall may not send from this address.';

/// The refusal shown under the sender address field, if the save was refused
/// for it.
String? _senderRefusal(Failure? failure) =>
    failure != null &&
        failure.kind != FailureKind.network &&
        failure.errors.contains(_senderNotListed)
    ? _senderNotListed
    : null;

/// The refusal for the banner: everything but what the address field shows.
Failure? _bannerFailure(Failure? failure) {
  if (failure == null || _senderRefusal(failure) == null) {
    return failure;
  }

  final rest = failure.errors.where((e) => e != _senderNotListed).toList();

  return rest.isEmpty ? null : Failure(kind: failure.kind, errors: rest);
}
