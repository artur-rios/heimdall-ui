import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/result/result.dart';
import '../layout/page_layout.dart';
import 'failure_banner.dart';

/// The placeholder a listing shows while its first page loads.
///
/// FR-UX-04's AF-10e: it occupies the same space the list will, so arriving
/// rows do not shift the layout under the user's pointer. Like the collection,
/// it adds no side margin of its own (the page gives it one) and takes the
/// listing's column.
class CollectionLoading extends StatelessWidget {
  const CollectionLoading({this.rows = 6, super.key});

  final int rows;

  @override
  Widget build(BuildContext context) {
    // Card-like blocks a visible step from the page in both themes: a
    // card's tone in light, the tone of a fill on a card in dark.
    final color = BifrostColors.of(context).raised;

    return PageColumn.list(
      child: ListView.builder(
        // The collection's own space above and below its rows.
        padding: const EdgeInsets.symmetric(vertical: BifrostSpace.s12),
        itemCount: rows,
        itemBuilder: (context, index) => Container(
          height: 72,
          margin: const EdgeInsets.only(bottom: BifrostSpace.s8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(BifrostRadius.card),
          ),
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
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(BifrostSpace.s24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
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
      ),
    ),
  );
}
