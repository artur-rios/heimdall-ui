// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'registration_invitation_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegistrationInvitationOutput _$RegistrationInvitationOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const [
      'id',
      'email',
      'status',
      'createdAt',
      'expiresAt',
      'usedAt',
      'revokedAt',
      'invitedById',
      'invitedByName',
    ],
    disallowNullValues: const ['id', 'status', 'createdAt', 'expiresAt'],
  );
  return RegistrationInvitationOutput(
    id: json['id'] as String?,
    email: json['email'] as String?,
    status: RegistrationInvitationOutput._read_status(json['status']),
    createdAt: RegistrationInvitationOutput._read_createdAt(json['createdAt']),
    expiresAt: RegistrationInvitationOutput._read_expiresAt(json['expiresAt']),
    usedAt: RegistrationInvitationOutput._read_usedAt(json['usedAt']),
    revokedAt: RegistrationInvitationOutput._read_revokedAt(json['revokedAt']),
    invitedById: json['invitedById'] as String?,
    invitedByName: json['invitedByName'] as String?,
  );
}

Map<String, dynamic> _$RegistrationInvitationOutputToJson(
  RegistrationInvitationOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'email': ?instance.email,
  'status': ?RegistrationInvitationOutput._write_status(instance.status),
  'createdAt': ?RegistrationInvitationOutput._write_createdAt(
    instance.createdAt,
  ),
  'expiresAt': ?RegistrationInvitationOutput._write_expiresAt(
    instance.expiresAt,
  ),
  'usedAt': ?RegistrationInvitationOutput._write_usedAt(instance.usedAt),
  'revokedAt': ?RegistrationInvitationOutput._write_revokedAt(
    instance.revokedAt,
  ),
  'invitedById': ?instance.invitedById,
  'invitedByName': ?instance.invitedByName,
};
