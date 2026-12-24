import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A record's state in a listing, "Active" or "Deleted", as the status pill
/// every list shares; the label is what the lists showed as plain text.
class RecordStatePill extends StatelessWidget {
  const RecordStatePill({required this.isDeleted, super.key});

  final bool isDeleted;

  @override
  Widget build(BuildContext context) => BifrostStatusPill(
    label: isDeleted ? 'Deleted' : 'Active',
    tone: isDeleted ? BifrostTone.neutral : BifrostTone.success,
  );
}
