import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/breakpoints.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../domain/registration_mode.dart';
import 'system_settings_controller.dart';

/// UI-41 — Heimdall's own settings: how administrators sign up.
class SystemSettingsScreen extends ConsumerStatefulWidget {
  const SystemSettingsScreen({super.key});

  @override
  ConsumerState<SystemSettingsScreen> createState() =>
      _SystemSettingsScreenState();
}

class _SystemSettingsScreenState extends ConsumerState<SystemSettingsScreen> {
  SystemSettingsController get _controller =>
      ref.read(systemSettingsControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  /// Closing asks first; opening again sends at once.
  Future<void> _choose(
    SystemSettingsLoaded state,
    RegistrationMode mode,
  ) async {
    if (mode == state.mode) {
      return;
    }

    if (mode == RegistrationMode.closed) {
      final confirmed = await showConfirm(
        context: context,
        title: 'Close Heimdall sign-up?',
        message:
            'Nobody can sign up to Heimdall until you reopen it. Pending '
            'invitations stop working.',
        confirmLabel: 'Close',
      );

      if (!confirmed || !mounted) {
        return;
      }
    }

    await _controller.setRegistrationMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(systemSettingsControllerProvider);

    return AppShell(
      currentRoute: '/system-settings',
      title: const Text('System settings'),
      body: switch (state) {
        SystemSettingsLoading() => const Center(
          child: CircularProgressIndicator(),
        ),
        SystemSettingsUnavailable(:final failure) => CollectionFailed(
          failure: failure,
          onRetry: _controller.load,
        ),
        final SystemSettingsLoaded loaded => _settings(loaded),
      },
    );
  }

  Widget _settings(SystemSettingsLoaded state) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: pageInsets(context),
      child: PageColumn.reading(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(BifrostSpace.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Heimdall sign-up',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    // A form's width, as a record's fields are.
                    FieldColumn(
                      child: _ModeChoice(
                        selected: state.mode,
                        onChosen: state.isBusy
                            ? null
                            : (mode) => _choose(state, mode),
                      ),
                    ),
                    if (state.failure case final refusal?) ...<Widget>[
                      const SizedBox(height: 8),
                      ErrorBanner(failure: refusal),
                    ],
                  ],
                ),
              ),
            ),
            if (state.mode.acceptsInvitations) ...<Widget>[
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: const Text('Invitations'),
                  subtitle: const Text(
                    'Invite administrators to sign up to Heimdall.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/system-settings/invitations'),
                ),
              ),
            ],
            // UI-46: who asked to be invited, whatever the mode.
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.hourglass_empty),
                title: const Text('Waiting list'),
                subtitle: const Text(
                  'Addresses left on the public page by people who want '
                  'an account.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/system-settings/waiting-list'),
              ),
            ),
            // UI-50: the customers' accounts, their plans and free grants.
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long),
                title: const Text('Customer accounts'),
                subtitle: const Text(
                  "Each customer's plan and usage; free plans granted or "
                  'ended, and accounts opened for Scope Admins.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/system-settings/customer-accounts'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The choice between Heimdall's two modes: a segmented control, or a radio
/// list on a compact window.
class _ModeChoice extends StatelessWidget {
  const _ModeChoice({required this.selected, required this.onChosen});

  /// The mode the API last confirmed.
  final RegistrationMode selected;

  /// `null` while a request is outstanding.
  final ValueChanged<RegistrationMode>? onChosen;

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
            for (final mode in RegistrationMode.heimdallModes)
              RadioListTile<RegistrationMode>(
                value: mode,
                enabled: chosen != null,
                contentPadding: EdgeInsets.zero,
                title: Text(mode.label),
                subtitle: Text(mode.heimdallDescription),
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
            for (final mode in RegistrationMode.heimdallModes)
              ButtonSegment<RegistrationMode>(
                value: mode,
                label: Text(mode.label),
                tooltip: mode.heimdallDescription,
                enabled: chosen != null,
              ),
          ],
          selected: <RegistrationMode>{selected},
          showSelectedIcon: false,
          onSelectionChanged: chosen == null
              ? null
              : (selection) => chosen(selection.single),
        ),
        const SizedBox(height: 8),
        Text(selected.heimdallDescription, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}
