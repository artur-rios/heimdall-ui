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
      'kind',
      'complimentaryPlan',
      'complimentaryUntil',
      'email',
      'status',
      'createdAt',
      'expiresAt',
      'usedAt',
      'revokedAt',
      'invitedById',
      'invitedByName',
      'invitedByApplicationId',
      'invitedByApplicationName',
      'delivery',
    ],
    disallowNullValues: const [
      'id',
      'kind',
      'status',
      'createdAt',
      'expiresAt',
      'delivery',
    ],
  );
  return RegistrationInvitationOutput(
    id: json['id'] as String?,
    kind: RegistrationInvitationOutput._read_kind(json['kind']),
    complimentaryPlan: json['complimentaryPlan'] as String?,
    complimentaryUntil: RegistrationInvitationOutput._read_complimentaryUntil(
      json['complimentaryUntil'],
    ),
    email: json['email'] as String?,
    status: RegistrationInvitationOutput._read_status(json['status']),
    createdAt: RegistrationInvitationOutput._read_createdAt(json['createdAt']),
    expiresAt: RegistrationInvitationOutput._read_expiresAt(json['expiresAt']),
    usedAt: RegistrationInvitationOutput._read_usedAt(json['usedAt']),
    revokedAt: RegistrationInvitationOutput._read_revokedAt(json['revokedAt']),
    invitedById: json['invitedById'] as String?,
    invitedByName: json['invitedByName'] as String?,
    invitedByApplicationId: json['invitedByApplicationId'] as String?,
    invitedByApplicationName: json['invitedByApplicationName'] as String?,
    delivery: RegistrationInvitationOutput._read_delivery(json['delivery']),
  );
}

Map<String, dynamic> _$RegistrationInvitationOutputToJson(
  RegistrationInvitationOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'kind': ?RegistrationInvitationOutput._write_kind(instance.kind),
  'complimentaryPlan': ?instance.complimentaryPlan,
  'complimentaryUntil': ?RegistrationInvitationOutput._write_complimentaryUntil(
    instance.complimentaryUntil,
  ),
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
  'invitedByApplicationId': ?instance.invitedByApplicationId,
  'invitedByApplicationName': ?instance.invitedByApplicationName,
  'delivery': ?RegistrationInvitationOutput._write_delivery(instance.delivery),
};
