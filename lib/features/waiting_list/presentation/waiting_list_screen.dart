import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/adaptive_collection.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/list_scaffold.dart';
import '../../../shared/widgets/notice.dart';
import '../domain/waiting_list_entry.dart';
import 'waiting_list_controller.dart';

/// UI-46 — the waiting list, for System Admins: confirmed or unconfirmed
/// entries, oldest first, optionally only those not invited yet; a selection
/// of them is removed at once, or invited as customers from Heimdall's send
/// form, which opens with their addresses.
class WaitingListScreen extends ConsumerStatefulWidget {
  const WaitingListScreen({super.key});

  static const Key removeKey = Key('waitingList.remove');
  static const Key inviteKey = Key('waitingList.invite');

  /// The checkbox that selects the entry [id].
  static Key selectKey(String id) => Key('waitingList.select.$id');

  @override
  ConsumerState<WaitingListScreen> createState() => _WaitingListScreenState();
}

class _WaitingListScreenState extends ConsumerState<WaitingListScreen> {
  /// The ids picked on the page on screen.
  final Set<String> _selected = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_controller.load());
    });
  }

  WaitingListController get _controller =>
      ref.read(waitingListControllerProvider.notifier);

  /// A selection is of the page it was made on; another page or filter
  /// starts without one.
  Future<void> _then(Future<void> Function() change) async {
    setState(_selected.clear);
    await change();
  }

  Future<void> _confirmRemove(List<WaitingListEntry> entries) async {
    final confirmed = await showConfirm(
      context: context,
      title: entries.length == 1
          ? 'Remove 1 entry?'
          : 'Remove ${entries.length} entries?',
      message: entries.length == 1
          ? '${entries.single.email} leaves the waiting list.'
          : 'These addresses leave the waiting list.',
      confirmLabel: 'Remove',
      destructive: true,
    );

    if (!confirmed || !mounted) {
      return;
    }

    setState(_selected.clear);
    await _controller.removeAll(entries);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(waitingListControllerProvider);
    final loaded = state is WaitingListLoaded ? state : null;
    final busy = loaded?.busy ?? false;
    final picked = <WaitingListEntry>[
      for (final entry in loaded?.page.items ?? const <WaitingListEntry>[])
        if (_selected.contains(entry.id)) entry,
    ];

    return AppShell(
      currentRoute: '/system-settings',
      title: const Text('Waiting list'),
      backRoute: '/system-settings',
      backTooltip: 'Back to system settings',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The filters and the notices take the listing's side margin and
          // column, so they start under the title with the table.
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pagePadding(context)),
            child: PageColumn.list(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: BifrostSpace.s12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        for (final (label, confirmed) in <(String, bool)>[
                          ('Confirmed', true),
                          ('Unconfirmed', false),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: state.query.confirmed == confirmed,
                            onSelected: busy
                                ? null
                                : (_) => _then(
                                    () => _controller.setConfirmed(confirmed),
                                  ),
                          ),
                        FilterChip(
                          label: const Text('Not invited yet'),
                          selected: state.query.invited == false,
                          onSelected: busy
                              ? null
                              : (only) => _then(
                                  () => _controller.setInvited(
                                    only ? false : null,
                                  ),
                                ),
                        ),
                        FilledButton.tonalIcon(
                          key: WaitingListScreen.inviteKey,
                          icon: const Icon(Icons.forward_to_inbox_outlined),
                          label: Text(
                            picked.isEmpty
                                ? 'Invite selected'
                                : 'Invite selected (${picked.length})',
                          ),
                          onPressed: busy || picked.isEmpty
                              ? null
                              : () => context.go(
                                  '/system-settings/invitations',
                                  extra: <String>[
                                    for (final entry in picked) entry.email,
                                  ],
                                ),
                        ),
                        FilledButton.icon(
                          key: WaitingListScreen.removeKey,
                          icon: const Icon(Icons.delete_outline),
                          label: Text(
                            picked.isEmpty
                                ? 'Remove selected'
                                : 'Remove selected (${picked.length})',
                          ),
                          onPressed: busy || picked.isEmpty
                              ? null
                              : () => _confirmRemove(picked),
                        ),
                      ],
                    ),
                  ),
                  if (loaded?.notice case final notice?)
                    Padding(
                      padding: const EdgeInsets.only(top: BifrostSpace.s12),
                      child: Notice(notice, icon: Icons.check_circle_outline),
                    ),
                  for (final MapEntry(key: email, value: failure)
                      in loaded?.removeFailures.entries ??
                          const <MapEntry<String, Never>>[])
                    Padding(
                      padding: const EdgeInsets.only(top: BifrostSpace.s12),
                      child: Notice(
                        '$email: ${failure.displayMessage}',
                        isError: true,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListScaffold(
              state: state,
              onRetry: _controller.load,
              forbidden: ListForbidden(
                message:
                    'Only a System Admin may see the waiting list. Nothing is '
                    'wrong with your session.',
                actionLabel: 'Back to Home',
                onAction: () => context.go('/'),
              ),
              empty: (WaitingListQuery query) => CollectionEmpty(
                title: query.confirmed
                    ? 'No confirmed entries.'
                    : 'No unconfirmed entries.',
                message: query.confirmed
                    ? 'Addresses confirmed from the public page are listed '
                          'here, oldest first.'
                    : 'Addresses not yet confirmed are kept seven days.',
                icon: Icons.hourglass_empty,
              ),
              loaded: (WaitingListLoaded loaded) =>
                  AdaptiveCollection<WaitingListEntry>(
                    items: loaded.page.items,
                    busy: loaded.busy,
                    pageNumber: loaded.page.pageNumber,
                    totalPages: loaded.page.totalPages,
                    totalItems: loaded.page.totalItems,
                    onPageChanged: (page) =>
                        _then(() => _controller.goToPage(page)),
                    titleLabel: 'Email',
                    title: (entry) => entry.email,
                    columns: _columns(context, busy: loaded.busy),
                  ),
            ),
          ),
        ],
      ),
    );
  }

  List<CollectionColumn<WaitingListEntry>> _columns(
    BuildContext context, {
    required bool busy,
  }) => <CollectionColumn<WaitingListEntry>>[
    CollectionColumn<WaitingListEntry>(
      label: 'Select',
      cell: (entry) => Checkbox(
        key: WaitingListScreen.selectKey(entry.id),
        value: _selected.contains(entry.id),
        semanticLabel: 'Select ${entry.email}',
        onChanged: busy
            ? null
            : (picked) => setState(
                () => picked ?? false
                    ? _selected.add(entry.id)
                    : _selected.remove(entry.id),
              ),
      ),
    ),
    CollectionColumn<WaitingListEntry>(
      label: 'Joined',
      cell: (entry) => Text(formatDateTime(context, entry.joinedAt)),
    ),
    CollectionColumn<WaitingListEntry>(
      label: 'Confirmed',
      cell: (entry) => Text(
        entry.confirmedAt == null
            ? '—'
            : formatDateTime(context, entry.confirmedAt!),
      ),
    ),
    CollectionColumn<WaitingListEntry>(
      label: 'Invited',
      cell: (entry) => Text(
        entry.invitedAt == null
            ? '—'
            : formatDateTime(context, entry.invitedAt!),
      ),
    ),
  ];
}
