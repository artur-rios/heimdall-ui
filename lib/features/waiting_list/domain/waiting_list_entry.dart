/// An address on Heimdall's waiting list, as a System Admin sees it (UI-46).
class WaitingListEntry {
  const WaitingListEntry({
    required this.id,
    required this.email,
    required this.joinedAt,
    this.confirmedAt,
  });

  final String id;
  final String email;
  final DateTime joinedAt;

  /// When the address was confirmed from its email; null until then.
  final DateTime? confirmedAt;
}
