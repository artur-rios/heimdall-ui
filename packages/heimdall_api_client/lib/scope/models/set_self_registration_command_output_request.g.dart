// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_self_registration_command_output_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetSelfRegistrationCommandOutput$Request
_$SetSelfRegistrationCommandOutput$RequestFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const [
      'id',
      'name',
      'description',
      'googleSignInEnabled',
      'registrationMode',
      'emailVerificationUrl',
      'passwordResetUrl',
      'registrationInvitationUrl',
      'senderAddress',
      'senderName',
      'ownerIds',
      'createdAt',
      'updatedAt',
    ],
    disallowNullValues: const [
      'id',
      'googleSignInEnabled',
      'registrationMode',
      'createdAt',
      'updatedAt',
    ],
  );
  return SetSelfRegistrationCommandOutput$Request(
    id: json['id'] as String?,
    name: json['name'] as String?,
    description: json['description'] as String?,
    googleSignInEnabled: json['googleSignInEnabled'] as bool?,
    registrationMode:
        SetSelfRegistrationCommandOutput$Request._read_registrationMode(
          json['registrationMode'],
        ),
    emailVerificationUrl: json['emailVerificationUrl'] as String?,
    passwordResetUrl: json['passwordResetUrl'] as String?,
    registrationInvitationUrl: json['registrationInvitationUrl'] as String?,
    senderAddress: json['senderAddress'] as String?,
    senderName: json['senderName'] as String?,
    ownerIds: (json['ownerIds'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    createdAt: SetSelfRegistrationCommandOutput$Request._read_createdAt(
      json['createdAt'],
    ),
    updatedAt: SetSelfRegistrationCommandOutput$Request._read_updatedAt(
      json['updatedAt'],
    ),
  );
}

Map<String, dynamic> _$SetSelfRegistrationCommandOutput$RequestToJson(
  SetSelfRegistrationCommandOutput$Request instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'name': ?instance.name,
  'description': ?instance.description,
  'googleSignInEnabled': ?instance.googleSignInEnabled,
  'registrationMode':
      ?SetSelfRegistrationCommandOutput$Request._write_registrationMode(
        instance.registrationMode,
      ),
  'emailVerificationUrl': ?instance.emailVerificationUrl,
  'passwordResetUrl': ?instance.passwordResetUrl,
  'registrationInvitationUrl': ?instance.registrationInvitationUrl,
  'senderAddress': ?instance.senderAddress,
  'senderName': ?instance.senderName,
  'ownerIds': ?instance.ownerIds,
  'createdAt': ?SetSelfRegistrationCommandOutput$Request._write_createdAt(
    instance.createdAt,
  ),
  'updatedAt': ?SetSelfRegistrationCommandOutput$Request._write_updatedAt(
    instance.updatedAt,
  ),
};
