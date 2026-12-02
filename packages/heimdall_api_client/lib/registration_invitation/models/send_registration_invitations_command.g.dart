// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'send_registration_invitations_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SendRegistrationInvitationsCommand _$SendRegistrationInvitationsCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['emails', 'lifetimeInSeconds']);
  return SendRegistrationInvitationsCommand(
    emails: (json['emails'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    lifetimeInSeconds:
        SendRegistrationInvitationsCommand._read_lifetimeInSeconds(
          json['lifetimeInSeconds'],
        ),
  );
}

Map<String, dynamic> _$SendRegistrationInvitationsCommandToJson(
  SendRegistrationInvitationsCommand instance,
) => <String, dynamic>{
  'emails': ?instance.emails,
  'lifetimeInSeconds':
      ?SendRegistrationInvitationsCommand._write_lifetimeInSeconds(
        instance.lifetimeInSeconds,
      ),
};
