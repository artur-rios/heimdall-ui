// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_application_invitation_permission_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetApplicationInvitationPermissionCommandOutput
_$SetApplicationInvitationPermissionCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['id', 'canSendRegistrationInvitations'],
    disallowNullValues: const ['id', 'canSendRegistrationInvitations'],
  );
  return SetApplicationInvitationPermissionCommandOutput(
    id: json['id'] as String?,
    canSendRegistrationInvitations:
        json['canSendRegistrationInvitations'] as bool?,
  );
}

Map<String, dynamic> _$SetApplicationInvitationPermissionCommandOutputToJson(
  SetApplicationInvitationPermissionCommandOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'canSendRegistrationInvitations': ?instance.canSendRegistrationInvitations,
};
