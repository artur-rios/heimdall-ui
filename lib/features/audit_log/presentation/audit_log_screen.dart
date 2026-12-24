import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/breakpoints.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/adaptive_collection.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../home/presentation/home_screen.dart' show roleLabel;
import '../domain/audit_entry.dart';
import 'audit_log_controller.dart';

/// Below this body height — the window's, less the app bar — the filter bar
/// folds, whatever the width.
const double _shortHeight = 480;

/// The most of the body height the filter bar and the note may take; past it
/// they scroll.
const double _barShare = 0.4;

/// UI-34 — the audit trail, newest first, for a System Admin.
class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  final TextEditingController _action = TextEditingController();
  final TextEditingController _actor = TextEditingController();
  final TextEditingController _target = TextEditingController();
  String? _actorError;
  String? _targetError;

  /// Whether the folded filter bar is open, on a compact or short window.
  bool _filtersOpen = false;

  @override
  void initState() {
    super.initState();
    // The controller outlives the screen, so a filter set on an earlier visit
    // is still applied: the fields must show it.
    final filter = ref.read(auditLogControllerProvider).query.filter;
    _action.text = filter.action ?? '';
    _actor.text = filter.actorId ?? '';
    _target.text = filter.targetId ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(auditLogControllerProvider.notifier).load());
    });
  }

  @override
  void dispose() {
    _action.dispose();
    _actor.dispose();
    _target.dispose();
    super.dispose();
  }

  AuditLogController get _controller =>
      ref.read(auditLogControllerProvider.notifier);

  /// AF-34d — an identifier that is not one is refused here, and nothing is sent.
  void _submitActor(String text) {
    final accepted = _controller.setActor(text);
    setState(() => _actorError = accepted ? null : 'Enter an identifier.');
  }

  void _submitTarget(String text) {
    final accepted = _controller.setTarget(text);
    setState(() => _targetError = accepted ? null : 'Enter an identifier.');
  }

  /// A refusal left over from an earlier submit would contradict what the
  /// field now holds, so an edit clears it.
  void _clearStale(VoidCallback clear, String? error) {
    if (error != null) {
      setState(clear);
    }
  }

  void _filterByActor(String id) {
    _actor.text = id;
    _submitActor(id);
  }

  void _filterByTarget(String id) {
    _target.text = id;
    _submitTarget(id);
  }

  void _clearFilters() {
    _action.clear();
    _actor.clear();
    _target.clear();
    setState(() {
      _actorError = null;
      _targetError = null;
    });
    unawaited(_controller.clearFilters());
  }

  Future<void> _pickDays(AuditLogFilter filter) async {
    final first = filter.firstDay;
    final last = filter.lastDay;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: first == null || last == null
          ? null
          : DateTimeRange(start: first, end: last),
    );

    if (!mounted) {
      return;
    }

    if (range != null) {
      await _controller.setDays(range.start, range.end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(auditLogControllerProvider);
    final filter = state.query.filter;

    return AppShell(
      currentRoute: '/audit-log',
      title: const Text('Audit log'),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // A compact or short window folds the bar behind a toggle, and the
          // bar never takes more than its share of the height, so the list
          // keeps room for its entries. "Short" is the window's height, not
          // the body's: a soft keyboard shrinks the body, and folding then
          // would take away the very field being typed in.
          final folds =
              context.breakpoint == Breakpoint.compact ||
              MediaQuery.sizeOf(context).height < _shortHeight + kToolbarHeight;

          // The bar, its note and the entries share the page's side margin
          // and the listing's column, so they start under the title together.
          final side = pagePadding(context);

          return Column(
            children: <Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * _barShare,
                ),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: PageColumn.list(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (folds) _filtersToggle(filter),
                        // Folded, the note goes with the bar: it is about what
                        // the actor filter can find.
                        if (!folds || _filtersOpen) ...<Widget>[
                          _filterBar(context, filter),
                          _note(context),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: switch (state) {
                    AuditLogLoading() => const CollectionLoading(),
                    // AF-34b, AF-34c, AF-34e — the returned errors, with a
                    // retry; the filters above are kept.
                    AuditLogFailed(:final failure) => CollectionFailed(
                      failure: failure,
                      onRetry: _controller.load,
                    ),
                    AuditLogLoaded(:final page, :final query)
                        when page.items.isEmpty =>
                      _empty(query),
                    final AuditLogLoaded loaded =>
                      AdaptiveCollection<AuditEntry>(
                        items: loaded.page.items,
                        busy: loaded.busy,
                        pageNumber: loaded.page.pageNumber,
                        totalPages: loaded.page.totalPages,
                        totalItems: loaded.page.totalItems,
                        onPageChanged: _controller.goToPage,
                        titleLabel: 'Action',
                        title: (entry) => entry.action,
                        subtitle: (entry) => _when(context, entry),
                        columns: _columns(context),
                      ),
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _note(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: BifrostSpace.s8),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        'An entry shows no actor when the action was anonymous, such as a '
        'sign-in, or when its attribution was cleared — after the attribution '
        'period, or once the person was erased. Filtering by actor cannot find '
        'these.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: BifrostColors.of(context).muted),
      ),
    ),
  );

  Widget _filtersToggle(AuditLogFilter filter) {
    final count = _activeFilters(filter);

    return Padding(
      padding: const EdgeInsets.only(top: BifrostSpace.s12),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          icon: Icon(_filtersOpen ? Icons.expand_less : Icons.filter_list),
          // The count, so a filter that is folded away is not forgotten.
          label: Text(count == 0 ? 'Filters' : 'Filters ($count)'),
          onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
        ),
      ),
    );
  }

  Widget _filterBar(BuildContext context, AuditLogFilter filter) => Padding(
    padding: const EdgeInsets.only(top: BifrostSpace.s12),
    child: Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range_outlined),
              label: Text(_datesLabel(context, filter)),
              onPressed: () => _pickDays(filter),
            ),
            if (filter.firstDay != null || filter.lastDay != null)
              IconButton(
                icon: const Icon(Icons.clear),
                tooltip: 'Clear the dates',
                onPressed: _controller.clearDays,
              ),
          ],
        ),
        _field(
          controller: _action,
          label: 'Action',
          width: _actionFieldWidth,
          hint: 'e.g. CreateScopeCommand',
          onSubmitted: _controller.setAction,
        ),
        _field(
          controller: _actor,
          label: 'Actor',
          error: _actorError,
          onSubmitted: _submitActor,
          onChanged: (_) => _clearStale(() => _actorError = null, _actorError),
        ),
        _field(
          controller: _target,
          label: 'Target',
          error: _targetError,
          onSubmitted: _submitTarget,
          onChanged: (_) =>
              _clearStale(() => _targetError = null, _targetError),
        ),
        // The three outcomes are one choice, so they wrap together rather
        // than leaving one of them alone on a line.
        Wrap(
          spacing: BifrostSpace.s8,
          runSpacing: BifrostSpace.s8,
          children: <Widget>[
            _outcomeChip('All', null, filter),
            _outcomeChip('Succeeded', true, filter),
            _outcomeChip('Refused', false, filter),
          ],
        ),
        if (filter.isFiltered)
          TextButton(
            onPressed: _clearFilters,
            child: const Text('Clear filters'),
          ),
      ],
    ),
  );

  /// The date range counts once, as it is one control.
  int _activeFilters(AuditLogFilter filter) => <bool>[
    filter.firstDay != null || filter.lastDay != null,
    filter.action != null,
    filter.actorId != null,
    filter.targetId != null,
    filter.succeeded != null,
  ].where((active) => active).length;

  String _datesLabel(BuildContext context, AuditLogFilter filter) {
    final first = filter.firstDay;
    final last = filter.lastDay;

    if (first == null || last == null) {
      return 'Dates';
    }

    final localizations = MaterialLocalizations.of(context);

    return '${localizations.formatShortDate(first)} – '
        '${localizations.formatShortDate(last)}';
  }

  String _when(BuildContext context, AuditEntry entry) =>
      entry.recordedAt == null
      ? '—'
      : formatDateTime(context, entry.recordedAt!);

  Widget _field({
    required TextEditingController controller,
    required String label,
    required ValueChanged<String> onSubmitted,
    ValueChanged<String>? onChanged,
    String? hint,
    String? error,
    double width = _fieldWidth,
  }) => SizedBox(
    width: width,
    child: TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: error,
        // The same as Enter, for a pointer or a keyboard without one.
        suffixIcon: IconButton(
          icon: const Icon(Icons.search),
          tooltip: 'Search',
          onPressed: () => onSubmitted(controller.text),
        ),
      ),
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
    ),
  );

  Widget _outcomeChip(String label, bool? outcome, AuditLogFilter filter) =>
      ChoiceChip(
        label: Text(label),
        selected: filter.succeeded == outcome,
        onSelected: (_) => _controller.setOutcome(outcome),
      );

  /// AF-34a.
  Widget _empty(AuditLogQuery query) => query.filter.isFiltered
      ? CollectionEmpty(
          title: 'No entries match these filters.',
          message: 'Try a wider date range or fewer filters.',
          icon: Icons.filter_alt_off_outlined,
          actionLabel: 'Clear filters',
          onAction: _clearFilters,
        )
      : const CollectionEmpty(
          title: 'The audit log is empty.',
          message: 'Nothing has been recorded yet.',
          icon: Icons.history,
        );

  List<CollectionColumn<AuditEntry>> _columns(BuildContext context) {
    final theme = Theme.of(context);

    return <CollectionColumn<AuditEntry>>[
      CollectionColumn<AuditEntry>(
        label: 'Outcome',
        cell: (entry) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            BifrostStatusPill(
              label: entry.succeeded ? 'Succeeded' : 'Refused',
              tone: entry.succeeded ? BifrostTone.success : BifrostTone.error,
            ),
            // The reason can run to 500 characters; it wraps rather than
            // widening the table.
            if (entry.failureReason case final reason?)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Text(reason, style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      ),
      CollectionColumn<AuditEntry>(
        label: 'Actor',
        cell: (entry) => _IdCell(
          id: entry.actorId,
          label: entry.actorRole == null ? null : roleLabel(entry.actorRole!),
          empty: 'None',
          copyTooltip: 'Copy the actor',
          filterTooltip: 'Filter by this actor',
          onFilter: _filterByActor,
        ),
      ),
      CollectionColumn<AuditEntry>(
        label: 'Target',
        cell: (entry) => _IdCell(
          id: entry.targetId,
          empty: '—',
          copyTooltip: 'Copy the target',
          filterTooltip: 'Filter by this target',
          onFilter: _filterByTarget,
        ),
      ),
    ];
  }
}

/// The first eight characters of [id] and an ellipsis.
String _shortened(String id) => id.length <= 8 ? id : '${id.substring(0, 8)}…';

/// An identifier that can be copied or used as a filter, with the role that
/// came with it when there is one.
class _IdCell extends StatelessWidget {
  const _IdCell({
    required this.id,
    required this.empty,
    required this.copyTooltip,
    required this.filterTooltip,
    required this.onFilter,
    this.label,
  });

  final String? id;
  final String? label;
  final String empty;
  final String copyTooltip;
  final String filterTooltip;
  final ValueChanged<String> onFilter;

  Future<void> _copy(BuildContext context, String id) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: id));
    messenger.showSnackBar(const SnackBar(content: Text('Identifier copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final id = this.id;

    if (id == null) {
      return Text(empty);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Shortened, so two identifiers leave room for the target; the
              // tooltip, the copy and the filter all use the full one.
              Tooltip(message: id, child: Text(_shortened(id))),
              if (label case final label?)
                Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.copy_outlined),
          tooltip: copyTooltip,
          onPressed: () => _copy(context, id),
        ),
        IconButton(
          icon: const Icon(Icons.filter_alt_outlined),
          tooltip: filterTooltip,
          onPressed: () => onFilter(id),
        ),
      ],
    );
  }
}

/// The width of the Actor and Target fields: narrow enough that the dates and
/// the three fields share a line in a 1440-wide window, where the outcome
/// choice wraps onto the next.
const double _fieldWidth = 200;

/// The Action field is wider: its hint, "e.g. CreateScopeCommand", is about
/// 187 px in the app's typeface, and the field adds its 16 px start padding
/// and the 48 px search button around it. Measured by
/// `audit_log_filter_fit_test.dart`.
const double _actionFieldWidth = 260;
