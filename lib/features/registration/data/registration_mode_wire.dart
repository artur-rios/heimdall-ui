import 'package:heimdall_api_client/api.dart';

import '../domain/registration_mode.dart';

/// [mode] as the API names it.
RegistrationModes registrationModeToWire(RegistrationMode mode) =>
    switch (mode) {
      RegistrationMode.closed => RegistrationModes.closed,
      RegistrationMode.inviteOnly => RegistrationModes.inviteOnly,
      RegistrationMode.openWithInvites => RegistrationModes.openWithInvites,
      RegistrationMode.openWithoutInvites =>
        RegistrationModes.openWithoutInvites,
    };

/// The API's [value] as a [RegistrationMode].
///
/// A mode this client does not know — a newer API's — throws a
/// [FormatException], which a repository's `catch` turns into
/// `kUnexpectedResponseMessage` rather than a guess at what it allows.
RegistrationMode registrationModeFromWire(RegistrationModes value) =>
    switch (value) {
      RegistrationModesKnown(value: RegistrationModesValue.closed) =>
        RegistrationMode.closed,
      RegistrationModesKnown(value: RegistrationModesValue.inviteOnly) =>
        RegistrationMode.inviteOnly,
      RegistrationModesKnown(value: RegistrationModesValue.openWithInvites) =>
        RegistrationMode.openWithInvites,
      RegistrationModesKnown(
        value: RegistrationModesValue.openWithoutInvites,
      ) =>
        RegistrationMode.openWithoutInvites,
      RegistrationModesUnknown(:final rawValue) => throw FormatException(
        'Unknown registration mode',
        rawValue,
      ),
    };
