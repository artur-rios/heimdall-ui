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

  final unusable = name.runes.any(
    (rune) => rune < 0x20 || rune == 0x7f || r'"<>@\'.runes.contains(rune),
  );

  return unusable ? r'Use no line breaks and none of " < > @ \.' : null;
}
