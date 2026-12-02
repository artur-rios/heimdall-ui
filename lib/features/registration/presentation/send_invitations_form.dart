import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/notice.dart';
import '../../scopes/presentation/scope_detail_controller.dart';
import '../domain/invitation_addresses.dart';
import '../domain/registration_invitation.dart';
import 'send_invitations_controller.dart';
import 'system_settings_controller.dart';

/// UI-42's send form: the addresses to invite to a target, scope or Heimdall,
/// how long the invitations last, and what became of each address.
///
/// The target's mode is read by the screen; this form only follows it, off
/// while the mode takes no invitations (AF-42d).
class SendInvitationsForm extends ConsumerStatefulWidget {
  const SendInvitationsForm({required this.target, super.key});

  final InvitationTarget target;

  @override
  ConsumerState<SendInvitationsForm> createState() =>
      _SendInvitationsFormState();
}

class _SendInvitationsFormState extends ConsumerState<SendInvitationsForm> {
  /// The validity and hours fields' width on a window with room for it.
  static const double _fieldMaxWidth = 280;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey _resultsKey = GlobalKey();
  final TextEditingController _emails = TextEditingController();
  final TextEditingController _hours = TextEditingController();
  InvitationValidity _validity = InvitationValidity.defaultValidity;

  SendInvitationsController get _controller =>
      ref.read(sendInvitationsControllerProvider(widget.target).notifier);

  @override
  void initState() {
    super.initState();
    // The outcome of a send from an earlier visit is not this one's.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.clear();
      }
    });
  }

  @override
  void dispose() {
    _emails.dispose();
    _hours.dispose();
    super.dispose();
  }

  /// Whether the target's mode accepts invitations, or `null` when that is
  /// not known: still being read, or refused (a gone scope, one not the
  /// user's), which the list below explains. A mode the API could not be
  /// asked for is left to the API, which answers `409` if it takes none
  /// (AF-42e).
  bool? _acceptsInvitations() => switch (widget.target) {
    ScopeTarget(:final scopeId) => switch (ref.watch(
      scopeDetailControllerProvider(scopeId),
    )) {
      ScopeDetailLoaded(:final scope) =>
        scope.registrationMode.acceptsInvitations,
      ScopeDetailUnavailable(:final failure) => _leftToTheApi(failure),
      ScopeDetailLoading() || ScopeDeleted() => null,
    },
    HeimdallTarget() => switch (ref.watch(systemSettingsControllerProvider)) {
      SystemSettingsLoaded(:final mode) => mode.acceptsInvitations,
      SystemSettingsUnavailable(:final failure) => _leftToTheApi(failure),
      SystemSettingsLoading() => null,
    },
  };

  /// `true` when reading the mode failed on the way rather than being
  /// refused, `null` otherwise.
  static bool? _leftToTheApi(Failure failure) => switch (failure.kind) {
    FailureKind.network || FailureKind.server || FailureKind.unknown => true,
    _ => null,
  };

  /// Why the form is off when reading the target's mode failed for a reason
  /// nothing else on the screen gives — a `429`, a refused request — or
  /// `null`. A mode left to the API needs none, and a refusal (a gone scope,
  /// one not the user's, a session gone) the list or the session explains.
  Failure? _modeReadFailure() {
    final failure = switch (widget.target) {
      ScopeTarget(:final scopeId) => switch (ref.watch(
        scopeDetailControllerProvider(scopeId),
      )) {
        ScopeDetailUnavailable(:final failure) => failure,
        _ => null,
      },
      HeimdallTarget() => switch (ref.watch(systemSettingsControllerProvider)) {
        SystemSettingsUnavailable(:final failure) => failure,
        _ => null,
      },
    };

    return switch (failure?.kind) {
      FailureKind.rateLimited ||
      FailureKind.validation ||
      FailureKind.conflict => failure,
      _ => null,
    };
  }

  /// AF-42d, in the words that say how to turn invitations on for the target.
  String get _notAcceptingMessage => switch (widget.target) {
    ScopeTarget() =>
      "This scope isn't accepting invitations. Change its registration mode "
          'first.',
    HeimdallTarget() =>
      "Heimdall isn't accepting invitations. Set Heimdall sign-up to Invite "
          'only first.',
  };

  /// AF-42a to AF-42c are refused here, before any request.
  Future<void> _send() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final customHours = _validity == InvitationValidity.custom
        ? parseCustomValidityHours(_hours.text)
        : null;

    final emails = parseInvitationAddresses(_emails.text);

    await _controller.send(
      emails: emails,
      lifetime: _validity.lifetime(customHours: customHours),
    );

    if (!mounted) {
      return;
    }

    _keepWhatWasNotSent(emails);

    // The form may scroll inside its share of the screen: the outcome, below
    // the control, is brought into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final results = _resultsKey.currentContext;

      if (results != null && results.mounted) {
        Scrollable.ensureVisible(results);
      }
    });
  }

  /// AF-42g — the addresses sent leave the field, so a second tap does not
  /// invite them again; the others stay, one a line, to be corrected. With
  /// none sent the text stays as typed.
  void _keepWhatWasNotSent(List<String> emails) {
    final results =
        ref.read(sendInvitationsControllerProvider(widget.target)).results ??
        const <InvitationSendResult>[];
    final sent = <String>{
      for (final result in results)
        if (result.outcome == InvitationSendOutcome.sent)
          result.email.trim().toLowerCase(),
    };

    if (sent.isEmpty) {
      return;
    }

    _emails.text = emails
        .where((email) => !sent.contains(email.toLowerCase()))
        .join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sendInvitationsControllerProvider(widget.target));
    final accepts = _acceptsInvitations();
    // Also held through a `429`'s wait (FR-UX-09).
    final enabled = accepts == true && !state.sending && !state.paused;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (accepts == false) ...<Widget>[
            Notice(_notAcceptingMessage, icon: Icons.info_outline),
            const SizedBox(height: 12),
          ],
          if (_modeReadFailure() case final failure?) ...<Widget>[
            ErrorBanner(failure: failure),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _emails,
            enabled: enabled,
            minLines: 2,
            maxLines: 5,
            keyboardType: TextInputType.multiline,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Email addresses',
              helperText: 'Separate them with commas, semicolons or new lines.',
              helperMaxLines: 2,
              errorMaxLines: 2,
            ),
            validator: (value) => validateInvitationAddresses(
              parseInvitationAddresses(value ?? ''),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              // At most this wide, and narrower when the window is: a fixed
              // width overflows once the text is enlarged.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _fieldMaxWidth),
                child: DropdownButtonFormField<InvitationValidity>(
                  initialValue: _validity,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Validity'),
                  items: <DropdownMenuItem<InvitationValidity>>[
                    for (final validity in InvitationValidity.values)
                      DropdownMenuItem<InvitationValidity>(
                        value: validity,
                        child: Text(
                          validity.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: enabled
                      ? (validity) => setState(
                          () => _validity =
                              validity ?? InvitationValidity.defaultValidity,
                        )
                      : null,
                ),
              ),
              if (_validity == InvitationValidity.custom)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _fieldMaxWidth),
                  child: TextFormField(
                    controller: _hours,
                    enabled: enabled,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Hours',
                      errorMaxLines: 2,
                    ),
                    validator: (value) =>
                        validateCustomValidityHours(value ?? ''),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Held while a send is in flight, so a second tap sends nothing.
          FilledButton(
            onPressed: enabled ? _send : null,
            child: const Text('Send invitations'),
          ),
          // AF-42e and AF-42f — nothing was sent.
          if (state.failure case final failure?) ...<Widget>[
            const SizedBox(height: 12),
            ErrorBanner(failure: failure),
          ],
          // AF-42g — every outcome beside the others, none of them an error.
          if (state.results case final results?
              when results.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            _SendResults(key: _resultsKey, results: results),
          ],
        ],
      ),
    );
  }
}

/// One row per address of the last send, in the order sent (FR-RG-09).
class _SendResults extends StatelessWidget {
  const _SendResults({required this.results, super.key});

  final List<InvitationSendResult> results;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // A live region, so a screen reader announces the outcome when it lands.
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final result in results)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    result.outcome == InvitationSendOutcome.sent
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    size: 20,
                    color: result.outcome == InvitationSendOutcome.sent
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(result.email),
                        Text(
                          result.outcome.label,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (result.outcome == InvitationSendOutcome.sent)
                          if (result.expiresAt case final expiresAt?)
                            Text(
                              'Expires ${formatDateTime(context, expiresAt)}',
                              style: theme.textTheme.bodySmall,
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
