// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'send_registration_invitations_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SendRegistrationInvitationsCommand _$SendRegistrationInvitationsCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const [
      'kind',
      'complimentaryPlan',
      'complimentaryUntil',
      'emails',
      'lifetimeInSeconds',
      'delivery',
    ],
  );
  return SendRegistrationInvitationsCommand(
    kind: json['kind'] as String?,
    complimentaryPlan: json['complimentaryPlan'] as String?,
    complimentaryUntil:
        SendRegistrationInvitationsCommand._read_complimentaryUntil(
          json['complimentaryUntil'],
        ),
    emails: (json['emails'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    lifetimeInSeconds:
        SendRegistrationInvitationsCommand._read_lifetimeInSeconds(
          json['lifetimeInSeconds'],
        ),
    delivery: json['delivery'] as String?,
  );
}

Map<String, dynamic> _$SendRegistrationInvitationsCommandToJson(
  SendRegistrationInvitationsCommand instance,
) => <String, dynamic>{
  'kind': ?instance.kind,
  'complimentaryPlan': ?instance.complimentaryPlan,
  'complimentaryUntil':
      ?SendRegistrationInvitationsCommand._write_complimentaryUntil(
        instance.complimentaryUntil,
      ),
  'emails': ?instance.emails,
  'lifetimeInSeconds':
      ?SendRegistrationInvitationsCommand._write_lifetimeInSeconds(
        instance.lifetimeInSeconds,
      ),
  'delivery': ?instance.delivery,
};
