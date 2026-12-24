import 'dart:async';
import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/adaptive_collection.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/list_scaffold.dart';
import '../../../shared/widgets/notice.dart';
import '../../scopes/presentation/scope_changes.dart';
import '../../scopes/presentation/scope_detail_controller.dart';
import '../../welcome/domain/plans.dart';
import '../domain/registration_invitation.dart';
import 'invitation_list_controller.dart';
import 'send_invitations_form.dart';
import 'system_settings_controller.dart';

/// UI-42 — a target's registration invitations, a scope's or Heimdall's: the
/// send form above the list, filtered by status, with a Revoke on each
/// pending one.
class InvitationsScreen extends ConsumerStatefulWidget {
  const InvitationsScreen({
    required this.target,
    this.initialEmails,
    super.key,
  });

  final InvitationTarget target;

  /// Addresses the send form starts with: the waiting-list entries a System
  /// Admin chose to invite (UI-46).
  final List<String>? initialEmails;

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
      // The scope also tells the send form its registration mode (AF-42d).
      if (widget.target case ScopeTarget(:final scopeId)) {
        final scope = ref.read(scopeDetailControllerProvider(scopeId));
        if (scope is! ScopeDetailLoaded) {
          unawaited(
            ref.read(scopeDetailControllerProvider(scopeId).notifier).load(),
          );
        }
      }

      // Heimdall's mode, for the send form, unless System settings has just
      // read it on the way here.
      if (widget.target is HeimdallTarget &&
          ref.read(systemSettingsControllerProvider) is! SystemSettingsLoaded) {
        unawaited(ref.read(systemSettingsControllerProvider.notifier).load());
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
    // A suspended scope sends no invitations; revoking one stays.
    final mayChange = switch (target) {
      ScopeTarget(:final scopeId) => scopeOffersChanges(ref, scopeId),
      HeimdallTarget() => true,
    };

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
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Everything above the list scrolls as one within what the list
            // leaves: doubled text, fifty outcomes or a keyboard would
            // otherwise push the page past the window.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight - _listShare(constraints),
              ),
              child: SingleChildScrollView(
                // The rows above the list take its side margin and column,
                // so they start under the title with the table.
                padding: EdgeInsets.fromLTRB(
                  pagePadding(context),
                  0,
                  pagePadding(context),
                  BifrostSpace.s12,
                ),
                child: PageColumn.list(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: BifrostSpace.s12),
                        child: Text(
                          _targetLabel(),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      if (target case ScopeTarget(:final scopeId))
                        Padding(
                          padding: const EdgeInsets.only(top: BifrostSpace.s12),
                          child: SuspendedScopeNotice(scopeId: scopeId),
                        ),
                      if (mayChange)
                        Padding(
                          padding: const EdgeInsets.only(top: BifrostSpace.s12),
                          child: SendInvitationsForm(
                            target: target,
                            initialEmails: widget.initialEmails,
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: BifrostSpace.s12),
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
                          padding: const EdgeInsets.only(top: BifrostSpace.s12),
                          child: ErrorBanner(failure: failure),
                        ),
                      if (loaded?.notice case final notice?)
                        Padding(
                          padding: const EdgeInsets.only(top: BifrostSpace.s12),
                          child: Notice(
                            notice,
                            icon: Icons.check_circle_outline,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: switch (state) {
                // Nothing listed, or the listing failed: a panel, which the
                // send form above can leave too short for on a compact
                // window.
                InvitationListLoaded(:final page) when page.items.isEmpty =>
                  _ScrollWhenShort(child: _list(state)),
                InvitationListFailed() => _ScrollWhenShort(child: _list(state)),
                // A page, or its placeholder, scrolls by itself.
                _ => _list(state),
              },
            ),
          ],
        ),
      ),
    );
  }

  /// The height the list keeps whatever is above it: half the body on a
  /// short window, enough for a few rows and the pager on a tall one.
  static double _listShare(BoxConstraints constraints) =>
      math.min(constraints.maxHeight / 2, 320);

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
      cell: (invitation) => BifrostStatusPill(
        label: invitation.status.label,
        tone: switch (invitation.status) {
          InvitationStatus.pending => BifrostTone.info,
          InvitationStatus.used => BifrostTone.success,
          InvitationStatus.revoked => BifrostTone.neutral,
          InvitationStatus.expired => BifrostTone.warning,
          InvitationStatus.exhausted => BifrostTone.warning,
        },
      ),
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
    // FR-RI-25: what a Heimdall invitation registers, and the plan a
    // customer one grants free. A scope's always registers its users.
    if (widget.target
        is HeimdallTarget) ...<CollectionColumn<RegistrationInvitation>>[
      CollectionColumn<RegistrationInvitation>(
        label: 'Kind',
        cell: (invitation) => Text(invitation.kind?.label ?? '—'),
      ),
      CollectionColumn<RegistrationInvitation>(
        label: 'Free plan',
        cell: (invitation) => Text(_freePlanLabel(context, invitation)),
      ),
    ],
    CollectionColumn<RegistrationInvitation>(
      label: 'Invited by',
      // FR-RI-26: an application that sent it with its own token is named with
      // an application icon. The API withholds a person sender once they are
      // gone.
      cell: (invitation) => switch (invitation.invitedByApplicationName) {
        final String application => Semantics(
          label: 'Application $application',
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.apps, size: 16),
              const SizedBox(width: 4),
              Flexible(child: Text(application)),
            ],
          ),
        ),
        null => Text(invitation.invitedByName ?? '—'),
      },
    ),
  ];
}

/// The plan a customer invitation grants free — "Growth, free", or "Growth,
/// free until 31 Jan 2027" — or a dash for none.
String _freePlanLabel(BuildContext context, RegistrationInvitation invitation) {
  final code = invitation.complimentaryPlan;

  if (code == null) {
    return '—';
  }

  final name =
      pricingPlans.where((plan) => plan.code == code).firstOrNull?.name ?? code;

  return switch (invitation.complimentaryUntil) {
    final until? =>
      '$name, free until '
          '${formatDate(context, until)}',
    null => '$name, free',
  };
}

/// [child] at the full height it is given, centred as it would be on its own,
/// and scrolled instead of overflowing when that height is too short.
class _ScrollWhenShort extends StatelessWidget {
  const _ScrollWhenShort({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: constraints.maxHeight,
          minWidth: constraints.maxWidth,
        ),
        child: child,
      ),
    ),
  );
}
