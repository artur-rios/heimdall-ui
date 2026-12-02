/// What UI-42's send form takes before anything goes to the API (FR-RG-08):
/// the addresses typed, and how long the invitations last.
///
/// Only the count and the validity are checked here. Whether an address is
/// one is the API's to say, per address (`Invalid`), so a malformed one is
/// sent as typed rather than refused locally.
library;

/// The most addresses one send takes; the API refuses more.
const int maxInvitationAddresses = 50;

/// The bounds of a custom validity, in whole hours: the API's lifetime of
/// 3600 to 2592000 seconds.
const int minCustomValidityHours = 1;
const int maxCustomValidityHours = 720;

const String _noAddress = 'Enter at least one email address.';
const String _tooManyAddresses =
    'Up to $maxInvitationAddresses addresses at a time.';
const String _hoursOutOfRange =
    'Between $minCustomValidityHours and $maxCustomValidityHours hours.';

final RegExp _separators = RegExp(r'[,;\r\n]');

/// The addresses in [text], separated by commas, semicolons or new lines:
/// each trimmed, blanks dropped, and every later repeat of an address in any
/// case dropped, in the order typed.
List<String> parseInvitationAddresses(String text) {
  final seen = <String>{};

  return <String>[
    for (final part in text.split(_separators))
      if (part.trim() case final address
          when address.isNotEmpty && seen.add(address.toLowerCase()))
        address,
  ];
}

/// Why [addresses] cannot be sent — none, or more than
/// [maxInvitationAddresses] — or `null` when they can.
String? validateInvitationAddresses(List<String> addresses) {
  if (addresses.isEmpty) {
    return _noAddress;
  }

  return addresses.length > maxInvitationAddresses ? _tooManyAddresses : null;
}

/// [text] as a custom validity in whole hours, or `null` when it is not a
/// whole number from [minCustomValidityHours] to [maxCustomValidityHours].
int? parseCustomValidityHours(String text) {
  final trimmed = text.trim();

  // Digits only: `int.tryParse` would also take a sign.
  if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
    return null;
  }

  final hours = int.tryParse(trimmed);

  return hours != null &&
          hours >= minCustomValidityHours &&
          hours <= maxCustomValidityHours
      ? hours
      : null;
}

/// Why [text] is no custom validity, or `null` when it is one.
String? validateCustomValidityHours(String text) =>
    parseCustomValidityHours(text) == null ? _hoursOutOfRange : null;

/// How long the invitations of one send last.
enum InvitationValidity {
  oneHour('1 hour', Duration(hours: 1)),
  oneDay('1 day', Duration(days: 1)),
  sevenDays('7 days', Duration(days: 7)),
  fourteenDays('14 days', Duration(days: 14)),
  thirtyDays('30 days', Duration(days: 30)),

  /// A whole number of hours the person types.
  custom('Custom', null);

  const InvitationValidity(this.label, this._duration);

  /// The API's own default lifetime.
  static const InvitationValidity defaultValidity = sevenDays;

  final String label;
  final Duration? _duration;

  /// The lifetime to send: the choice's own, or [customHours] for [custom],
  /// which the caller has checked with [parseCustomValidityHours].
  Duration lifetime({int? customHours}) =>
      _duration ?? Duration(hours: customHours!);
}
