/// Who a scope's email comes from (FR-SR-16): mirrored from the API's
/// `SetScopeEmailLinksCommandValidator`, so the form refuses what the API
/// would. The API stays the authority — it also asks the email service
/// whether Heimdall may send from the address — and this only spares the
/// round trip.
library;

/// The longest sender address the API stores.
const int senderAddressMaxLength = 254;

/// The longest sender name the API stores.
const int senderNameMaxLength = 64;

/// Why [value] is not one usable address, or `null` when it is — an empty one
/// included, since an empty sender is a clear, not an error.
String? validateSenderAddress(String? value) {
  final address = value?.trim() ?? '';

  if (address.isEmpty) {
    return null;
  }

  if (address.length > senderAddressMaxLength) {
    return 'Use at most $senderAddressMaxLength characters.';
  }

  final at = address.indexOf('@');
  final one =
      at > 0 &&
      at == address.lastIndexOf('@') &&
      at < address.length - 1 &&
      !address.contains(RegExp(r'[\s<>"]'));

  return one ? null : 'Enter one email address.';
}

/// Why [value] is not a usable display name, or `null` when it is — an empty
/// one included.
String? validateSenderName(String? value) {
  final name = value?.trim() ?? '';

  if (name.isEmpty) {
    return null;
  }

  if (name.length > senderNameMaxLength) {
    return 'Use at most $senderNameMaxLength characters.';
  }

  // The untrimmed value: Dart's trim() drops a byte order mark that .NET's
  // Trim() keeps, so checking the trimmed name could pass one Heimdall refuses.
  final unusable = value!.runes.any(
    (rune) => _isInvisible(rune) || r'"<>@\'.runes.contains(rune),
  );

  return unusable
      ? r'Use no line breaks or invisible characters and none of " < > @ \.'
      : null;
}

/// Hermes' rule for a display name (its FR-SN-03), as .NET reads it: a control
/// character (C0, DEL, C1), a format character (Unicode category Cf: soft
/// hyphen, bidirectional marks and overrides, zero-width characters, the byte
/// order mark, tags…), or a line or paragraph separator.
bool _isInvisible(int rune) =>
    rune < 0x20 ||
    (rune >= 0x7f && rune <= 0x9f) ||
    _formatRanges.any((range) => rune >= range.$1 && rune <= range.$2);

const _formatRanges = <(int, int)>[
  (0x00AD, 0x00AD),
  (0x0600, 0x0605),
  (0x061C, 0x061C),
  (0x06DD, 0x06DD),
  (0x070F, 0x070F),
  (0x0890, 0x0891),
  (0x08E2, 0x08E2),
  (0x180E, 0x180E),
  (0x200B, 0x200F),
  (0x2028, 0x202E),
  (0x2060, 0x2064),
  (0x2066, 0x206F),
  (0xFEFF, 0xFEFF),
  (0xFFF9, 0xFFFB),
  (0x110BD, 0x110BD),
  (0x110CD, 0x110CD),
  (0x13430, 0x1343F),
  (0x1BCA0, 0x1BCA3),
  (0x1D173, 0x1D17A),
  (0xE0001, 0xE0001),
  (0xE0020, 0xE007F),
];
