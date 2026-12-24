import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/result/result.dart';
import 'failure_banner.dart';

/// The placeholder a listing shows while its first page loads.
///
/// FR-UX-04's AF-10e: it occupies the same space the list will, so arriving
/// rows do not shift the layout under the user's pointer.
class CollectionLoading extends StatelessWidget {
  const CollectionLoading({this.rows = 6, super.key});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final color = BifrostColors.of(context).raised;

    return ListView.builder(
      padding: const EdgeInsets.all(BifrostSpace.s12),
      itemCount: rows,
      itemBuilder: (context, index) => Container(
        height: 72,
        margin: const EdgeInsets.only(bottom: BifrostSpace.s8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(BifrostRadius.card),
        ),
      ),
    );
  }
}

/// What a listing shows when it has nothing to show.
///
/// FR-UX-06: "nothing here yet" and "nothing matched your filter" are different
/// situations with different next actions, so the caller says which this is.
class CollectionEmpty extends StatelessWidget {
  const CollectionEmpty({
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => BifrostEmptyState(
    icon: icon,
    title: title,
    message: message,
    action: switch (actionLabel) {
      final String label => FilledButton(
        onPressed: onAction,
        child: Text(label),
      ),
      null => null,
    },
  );
}

/// What a listing shows when the request failed.
///
/// FR-UX-07: the filters that produced the request are untouched, so the retry
/// asks the same question again rather than a fresh one.
class CollectionFailed extends StatelessWidget {
  const CollectionFailed({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final Failure failure;

  /// `null` while a retry is already in flight.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) =>
      // The state's own title would be a text of its own beside the banner's,
      // which already says what failed, so it is left empty; the banner and
      // Heimdall's retry (visible and disabled while a retry is in flight)
      // take the place of its message and its button.
      BifrostErrorState(
        title: '',
        action: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (failure.kind == FailureKind.network)
              RetryBanner(onRetry: onRetry)
            else if (failure.kind == FailureKind.paymentRequired)
              // A suspended account stays suspended on a retry.
              ErrorBanner(failure: failure)
            else ...<Widget>[
              ErrorBanner(failure: failure),
              const SizedBox(height: BifrostSpace.s16),
              FilledButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      );
}
