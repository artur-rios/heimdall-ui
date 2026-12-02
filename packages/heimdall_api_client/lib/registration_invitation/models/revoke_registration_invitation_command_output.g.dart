// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'revoke_registration_invitation_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RevokeRegistrationInvitationCommandOutput
_$RevokeRegistrationInvitationCommandOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(json, allowedKeys: const ['id'], disallowNullValues: const ['id']);
  return RevokeRegistrationInvitationCommandOutput(id: json['id'] as String?);
}

Map<String, dynamic> _$RevokeRegistrationInvitationCommandOutputToJson(
  RevokeRegistrationInvitationCommandOutput instance,
) => <String, dynamic>{'id': ?instance.id};
