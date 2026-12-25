import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// More for a confirmation to show — what else the action takes, say — read
/// just before it opens.
class ConfirmDetails {
  const ConfirmDetails(this.content, {this.blocksConfirm = false});

  /// Shown above the dialog's message.
  final Widget content;

  /// Whether the action cannot go ahead, which keeps the confirm button off;
  /// [content] says why.
  final bool blocksConfirm;
}

/// Asks before something that cannot simply be undone.
///
/// Returns `true` only when the user confirmed; dismissing the dialog any
/// other way is a "no", which is what the cancelled alternative flows of the
/// deletion use cases require.
///
/// [destructive] marks a confirmation that loses something (a deletion, a
/// revocation, discarded work): the confirm button takes the error colours and
/// Cancel, not the confirm button, takes the focus, so Enter pressed by reflex
/// cancels instead of destroying.
Future<bool> showConfirm({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
  ConfirmDetails? details,
}) async {
  // From medium up an AlertDialog, in a compact window a bottom sheet; the
  // buttons, their order and what they return are the same in both. Barrier
  // tap, back and swipe-down pop null, which is a "no" below.
  final confirmed = await showBifrostDialog<bool>(
    context: context,
    size: BifrostDialogSize.confirmation,
    title: title,
    content: (context) => details == null
        ? Text(message)
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              details.content,
              const SizedBox(height: BifrostSpace.s16),
              Text(message),
            ],
          ),
    actions: (context) => <Widget>[
      TextButton(
        autofocus: destructive,
        onPressed: () => Navigator.of(context).pop(false),
        child: Text(cancelLabel),
      ),
      FilledButton(
        style: confirmButtonStyle(context, destructive),
        onPressed: details?.blocksConfirm ?? false
            ? null
            : () => Navigator.of(context).pop(true),
        child: Text(confirmLabel),
      ),
    ],
  );

  return confirmed ?? false;
}

/// Asks before something irreversible, and will not let the user agree until
/// they have typed [confirmationValue] exactly.
///
/// The typing is the point: it is what stops a permanent deletion from being
/// one careless tap, and it is why the confirm control stays disabled until the
/// value matches.
///
/// [destructive] gives the confirm button the error colours. The text field
/// keeps the focus either way: typing is what the user came to do, and Enter
/// confirms nothing until the value matches.
Future<bool> showTypeToConfirm({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmationValue,
  required String fieldLabel,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
  ConfirmDetails? details,
}) async {
  final confirmed = await showBifrostDialogRoute<bool>(
    context: context,
    size: BifrostDialogSize.confirmation,
    builder: (context) => _TypeToConfirmDialog(
      title: title,
      message: message,
      confirmationValue: confirmationValue,
      fieldLabel: fieldLabel,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      details: details,
    ),
  );

  return confirmed ?? false;
}

class _TypeToConfirmDialog extends StatefulWidget {
  const _TypeToConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmationValue,
    required this.fieldLabel,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.destructive,
    this.details,
  });

  final String title;
  final String message;
  final String confirmationValue;
  final String fieldLabel;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final ConfirmDetails? details;

  @override
  State<_TypeToConfirmDialog> createState() => _TypeToConfirmDialogState();
}

class _TypeToConfirmDialogState extends State<_TypeToConfirmDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// A match of the trimmed texts, not a case-folded one: a name another client
  /// stored with stray whitespace is shown, and must be typed, without it.
  /// A confirmation that accepts nearly the right value is not much of one.
  bool get _matches => _typed.text.trim() == widget.confirmationValue.trim();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BifrostDialogLayout(
      size: BifrostDialogSize.confirmation,
      title: widget.title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.details case final details?) ...<Widget>[
            details.content,
            const SizedBox(height: BifrostSpace.s16),
          ],
          Text(widget.message),
          const SizedBox(height: BifrostSpace.s16),
          Text(widget.confirmationValue, style: theme.textTheme.titleMedium),
          const SizedBox(height: BifrostSpace.s8),
          TextField(
            controller: _typed,
            autofocus: true,
            decoration: InputDecoration(labelText: widget.fieldLabel),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          style: confirmButtonStyle(context, widget.destructive),
          onPressed: _matches && !(widget.details?.blocksConfirm ?? false)
              ? () => Navigator.of(context).pop(true)
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// The confirm button's look: the error colours when the action [destructive]ly
/// loses something, the theme's own otherwise.
ButtonStyle? confirmButtonStyle(BuildContext context, bool destructive) {
  if (!destructive) {
    return null;
  }

  final scheme = Theme.of(context).colorScheme;

  return FilledButton.styleFrom(
    backgroundColor: scheme.error,
    foregroundColor: scheme.onError,
  );
}
