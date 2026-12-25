import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../layout/page_layout.dart';
import '../widgets/confirm_dialog.dart';
import 'form_feedback.dart';

/// How a field looks in a record's view mode and in its edit mode.
///
/// A record is shown read-only until the person asks to change it, so a stray
/// keystroke can never turn into an edit. In view mode the field drops its
/// character counter, and its outline at rest (focus still shows); it reads
/// as a labelled value. In edit mode it is an ordinary input again.
InputDecoration recordFieldDecoration(
  BuildContext context, {
  required String label,
  required bool editing,
  String? helperText,
}) {
  if (editing) {
    return InputDecoration(labelText: label, helperText: helperText);
  }

  final theme = Theme.of(context);
  // The theme outlines a field in each of its states, so every resting state
  // the theme draws is overridden here, not only the fallback border. The
  // focused state is left to the theme: a read-only field is still reached
  // with Tab, and focus must show.
  const none = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(BifrostRadius.field)),
    borderSide: BorderSide.none,
  );

  return InputDecoration(
    labelText: label,
    filled: true,
    // The value sits on its section's card, in the card's tone.
    fillColor: theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow,
    border: none,
    enabledBorder: none,
    disabledBorder: none,
    // The counter is about typing, and nothing is being typed.
    counterText: '',
  );
}

/// Asks before an edit with unsaved changes is left behind; `true` when there
/// is nothing to lose or the person chose to discard it.
Future<bool> confirmDiscardChanges(
  BuildContext context, {
  required bool hasChanges,
}) async =>
    !hasChanges ||
    await showConfirm(
      context: context,
      title: 'Discard your changes?',
      message: 'What you have changed has not been saved and will be lost.',
      confirmLabel: 'Discard',
      destructive: true,
      cancelLabel: 'Keep editing',
    );

/// A record's editable fields, with the control that unlocks them and the
/// controls that end the edit.
///
/// [editing] is owned by the screen. While it is `false` the section offers
/// **Edit** (when [mayEdit]); while it is `true` it offers **Cancel** and
/// **Save changes**, the latter disabled — and explained — until something
/// differs.
class EditableSection extends StatelessWidget {
  const EditableSection({
    required this.title,
    required this.editing,
    required this.mayEdit,
    required this.saving,
    required this.canSave,
    required this.onEdit,
    required this.onCancel,
    required this.onSave,
    required this.child,
    this.editLabel = 'Edit',
    super.key,
  });

  final String title;
  final bool editing;

  /// Whether this caller may change the record at all. A record they may not
  /// change is shown without the Edit control rather than with one that the
  /// API would refuse.
  final bool mayEdit;
  final bool saving;

  /// Whether anything differs from the stored record.
  final bool canSave;
  final VoidCallback onEdit;
  final VoidCallback onCancel;
  final VoidCallback onSave;
  final Widget child;
  final String editLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          BifrostSpace.s16,
          BifrostSpace.s8,
          BifrostSpace.s16,
          BifrostSpace.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 48,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                  if (editing)
                    Text(
                      'Editing',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    )
                  else if (mayEdit)
                    TextButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(editLabel),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // The card spans the page's column; its fields and the controls
            // that end the edit are a form's width.
            FieldColumn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  child,
                  if (editing) ...<Widget>[
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          // The theme's height, the same as Save beside it.
                          child: OutlinedButton(
                            onPressed: saving ? null : onCancel,
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: (saving || !canSave) ? null : onSave,
                            child: saving
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Save changes'),
                          ),
                        ),
                      ],
                    ),
                    // Says why Save is disabled.
                    if (!saving && !canSave) const NothingToSaveHint(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
