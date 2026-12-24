import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/notice.dart';
import '../domain/customer_account.dart';

/// FR-BI-07 — what deleting or erasing a person takes with them, as the API
/// previews it: the billed scopes that go, those that stay frozen with their
/// other owners, and the unbilled ones that stop the deletion.
///
/// [self] words it for the person themselves ("you"), or for a System Admin
/// reading about someone else ("they"). On an [erasure] request a blocking
/// scope doesn't refuse it: the request is recorded and waits (AF-42d).
class DeletionImpactView extends StatelessWidget {
  const DeletionImpactView(
    this.impact, {
    required this.self,
    this.erasure = false,
    super.key,
  });

  final DeletionImpact impact;
  final bool self;
  final bool erasure;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      if (impact.deleted.isNotEmpty)
        _Section(
          title: 'Will be deleted',
          lead: 'With their users and applications:',
          scopes: impact.deleted,
          detail: (scope) =>
              '${_count(scope.users, 'user')}, '
              '${_count(scope.applications, 'application')}',
        ),
      if (impact.frozen.isNotEmpty)
        _Section(
          title: 'Will stay, without a paying account',
          lead:
              'Their users keep signing in, but they take no new users until '
              'a System Admin moves them to another owner\'s account:',
          scopes: impact.frozen,
          detail: (scope) => scope.otherOwners.isEmpty
              ? 'Kept by its other owners'
              : 'Kept by ${_names(scope.otherOwners)}',
        ),
      if (impact.blocking.isNotEmpty && erasure)
        _Section(
          title: 'Waits for another owner',
          lead:
              'You are the only owner of these scopes. Your request is '
              'recorded and its deadline runs, but your account stays as it '
              'is until each has another owner or is deleted:',
          scopes: impact.blocking,
        )
      else if (impact.blocking.isNotEmpty)
        _Section(
          title: 'Blocks this',
          lead: self
              ? 'You are the only owner of these scopes. Add another owner to '
                    'each, or delete it, first:'
              : 'They are the only owner of these scopes. Add another owner '
                    'to each, or delete it, first:',
          scopes: impact.blocking,
          isError: true,
        ),
    ],
  );
}

/// The details a deletion's confirmation shows for [result]: nothing when the
/// deletion takes no scope, the preview otherwise. A preview that could not
/// be read holds the confirmation — the person is told everything a deletion
/// takes before they confirm it — and so does a blocking scope, which the API
/// refuses, except on an [erasure] request, which it records to wait.
ConfirmDetails? deletionConfirmDetails(
  Result<DeletionImpact> result, {
  required bool self,
  bool erasure = false,
}) => switch (result) {
  Success(value: final impact) when impact.isEmpty => null,
  Success(value: final impact) => ConfirmDetails(
    DeletionImpactView(impact, self: self, erasure: erasure),
    blocksConfirm: !erasure && impact.blocking.isNotEmpty,
  ),
  FailureResult(:final failure) => ConfirmDetails(
    Notice(
      "What this deletion takes couldn't be read: "
      '${failure.displayMessage} Close this and try again.',
      isError: true,
    ),
    blocksConfirm: true,
  ),
};

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.lead,
    required this.scopes,
    this.detail,
    this.isError = false,
  });

  final String title;
  final String lead;
  final List<ScopeImpact> scopes;
  final String Function(ScopeImpact scope)? detail;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: BifrostSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: isError ? theme.colorScheme.error : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(lead),
          for (final scope in scopes)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(scope.name, style: theme.textTheme.bodyLarge),
                  if (detail case final detail?)
                    Text(detail(scope), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "1 user", "3 users".
String _count(int count, String noun) => '$count $noun${count == 1 ? '' : 's'}';

/// "Grace", "Grace and Alan", "Grace, Alan and Edsger".
String _names(List<String> names) => switch (names) {
  [final only] => only,
  [...final rest, final last] => '${rest.join(', ')} and $last',
  _ => '',
};
