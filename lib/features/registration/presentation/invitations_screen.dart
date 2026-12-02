import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/widgets/adaptive_collection.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/list_scaffold.dart';
import '../../../shared/widgets/notice.dart';
import '../../scopes/presentation/scope_detail_controller.dart';
import '../domain/registration_invitation.dart';
import 'invitation_list_controller.dart';

/// UI-42 — a target's registration invitations, a scope's or Heimdall's: the
/// list, filtered by status, with a Revoke on each pending one.
class InvitationsScreen extends ConsumerStatefulWidget {
  const InvitationsScreen({required this.target, super.key});

  final InvitationTarget target;

  @override
  ConsumerState<InvitationsScreen> createState() => _InvitationsScreenState();
}

class _InvitationsScreenState extends ConsumerState<InvitationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_controller.load());

      // A deep link or a refresh arrives without the scope page having read
      // the scope, so it is read once here for the scope's name. Only here,
      // so a scope that cannot be read is not asked for again.
      if (widget.target case ScopeTarget(:final scopeId)) {
        final scope = ref.read(scopeDetailControllerProvider(scopeId));
        if (scope is! ScopeDetailLoaded) {
          unawaited(
            ref.read(scopeDetailControllerProvider(scopeId).notifier).load(),
          );
        }
      }
    });
  }

  InvitationListController get _controller =>
      ref.read(invitationListControllerProvider(widget.target).notifier);

  /// AF-42j — a dialog the user closes sends nothing.
  Future<void> _confirmRevoke(RegistrationInvitation invitation) async {
    final confirmed = await showConfirm(
      context: context,
      title: 'Revoke the invitation?',
      message: 'The code sent to ${invitation.email} stops working.',
      confirmLabel: 'Revoke',
      destructive: true,
    );

    if (!confirmed || !mounted) {
      return;
    }

    await _controller.revoke(invitation);
  }

  /// The scope's name once it is read, the identifier until then; Heimdall's
  /// own invitations make System Admins, which is said instead.
  String _targetLabel() => switch (widget.target) {
    ScopeTarget(:final scopeId) => switch (ref.watch(
      scopeDetailControllerProvider(scopeId),
    )) {
      ScopeDetailLoaded(:final scope) => scope.name,
      _ => scopeId,
    },
    HeimdallTarget() => 'Heimdall — each invitation creates a System Admin.',
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(invitationListControllerProvider(widget.target));
    final target = widget.target;
    final loaded = state is InvitationListLoaded ? state : null;
    // Held while a revoke or a page is in flight: a filter changed then would
    // overtake the reload a revoke ends with.
    final busy = loaded?.busy ?? false;

    return AppShell(
      currentRoute: switch (target) {
        ScopeTarget() => '/scopes',
        HeimdallTarget() => '/system-settings',
      },
      title: const Text('Invitations'),
      backRoute: switch (target) {
        ScopeTarget(:final scopeId) => '/scopes/$scopeId',
        HeimdallTarget() => '/system-settings',
      },
      backTooltip: switch (target) {
        ScopeTarget() => 'Back to the scope',
        HeimdallTarget() => 'Back to system settings',
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Text(
              _targetLabel(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          // ---------------------------------------------------------------
          // UI-42 send form (Task 7) goes here, above the list. Once at
          // least one address is sent it calls
          // `invitationListControllerProvider(target).notifier.reload()`.
          // ---------------------------------------------------------------
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final status in <InvitationStatus?>[
                  null,
                  ...InvitationStatus.values,
                ])
                  ChoiceChip(
                    label: Text(status?.label ?? 'All'),
                    selected: state.query.status == status,
                    onSelected: busy
                        ? null
                        : (_) => _controller.setStatus(status),
                  ),
              ],
            ),
          ),
          if (loaded?.revokeFailure case final failure?)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: ErrorBanner(failure: failure),
            ),
          if (loaded?.notice case final notice?)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Notice(notice, icon: Icons.check_circle_outline),
            ),
          Expanded(child: _list(state)),
        ],
      ),
    );
  }

  Widget _list(InvitationListState state) {
    // AF-42m's sibling: the scope itself is gone, which retrying cannot mend.
    if (state case InvitationListFailed(:final failure)
        when failure.kind == FailureKind.notFound &&
            widget.target is ScopeTarget) {
      return CollectionEmpty(
        title: 'Scope not found.',
        message: 'It may have been deleted.',
        actionLabel: 'Back to scopes',
        onAction: () => context.go('/scopes'),
      );
    }

    // AF-42l — the returned errors, with a retry that keeps the filter.
    return ListScaffold(
      state: state,
      onRetry: _controller.load,
      // AF-42m.
      forbidden: switch (widget.target) {
        ScopeTarget() => ListForbidden.scope(
          onAction: () => context.go('/scopes'),
        ),
        HeimdallTarget() => ListForbidden(
          message:
              "Only a System Admin may see Heimdall's invitations. Nothing "
              'is wrong with your session.',
          actionLabel: 'Back to Home',
          onAction: () => context.go('/'),
        ),
      },
      empty: _empty,
      loaded: (InvitationListLoaded loaded) =>
          AdaptiveCollection<RegistrationInvitation>(
            items: loaded.page.items,
            busy: loaded.busy,
            pageNumber: loaded.page.pageNumber,
            totalPages: loaded.page.totalPages,
            totalItems: loaded.page.totalItems,
            onPageChanged: _controller.goToPage,
            titleLabel: 'Email',
            title: (invitation) => invitation.email,
            columns: _columns(context, busy: loaded.busy),
          ),
    );
  }

  /// AF-42k — nothing sent yet, or nothing of the chosen status.
  Widget _empty(InvitationQuery query) => switch (query.status) {
    null => const CollectionEmpty(
      title: 'No invitations sent yet.',
      message: 'Invitations sent from here are listed with where they stand.',
      icon: Icons.mail_outline,
    ),
    final status => CollectionEmpty(
      title: 'No ${status.label.toLowerCase()} invitations.',
      message: 'None of the invitations sent is ${status.label.toLowerCase()}.',
      icon: Icons.mail_outline,
      actionLabel: 'Show all',
      onAction: () => _controller.setStatus(null),
    ),
  };

  List<CollectionColumn<RegistrationInvitation>> _columns(
    BuildContext context, {
    required bool busy,
  }) => <CollectionColumn<RegistrationInvitation>>[
    CollectionColumn<RegistrationInvitation>(
      label: 'Status',
      cell: (invitation) => Text(invitation.status.label),
    ),
    // Beside the address it acts on rather than at the far end: the dates
    // are wide, and a last column starts off-screen on a medium window.
    CollectionColumn<RegistrationInvitation>(
      label: 'Revoke',
      cell: (invitation) => invitation.status == InvitationStatus.pending
          ? IconButton(
              icon: const Icon(Icons.block),
              tooltip: 'Revoke the invitation to ${invitation.email}',
              // Held while a revoke or a page is in flight.
              onPressed: busy ? null : () => _confirmRevoke(invitation),
            )
          : const Text('—'),
    ),
    CollectionColumn<RegistrationInvitation>(
      label: 'Expires',
      cell: (invitation) => Text(formatDateTime(context, invitation.expiresAt)),
    ),
    CollectionColumn<RegistrationInvitation>(
      label: 'Invited by',
      // The API withholds the sender once that person is gone.
      cell: (invitation) => Text(invitation.invitedByName ?? '—'),
    ),
  ];
}
