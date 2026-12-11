// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_application_invitation_permission_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetApplicationInvitationPermissionCommand
_$SetApplicationInvitationPermissionCommandFromJson(Map<String, dynamic> json) {
  $checkKeys(json, allowedKeys: const ['enabled']);
  return SetApplicationInvitationPermissionCommand(
    enabled: json['enabled'] as bool?,
  );
}

Map<String, dynamic> _$SetApplicationInvitationPermissionCommandToJson(
  SetApplicationInvitationPermissionCommand instance,
) => <String, dynamic>{'enabled': ?instance.enabled};
