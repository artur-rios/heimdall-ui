// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_scope_registration_mode_command_output_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetScopeRegistrationModeCommandOutput$Response
_$SetScopeRegistrationModeCommandOutput$ResponseFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const [
      'id',
      'name',
      'description',
      'googleSignInEnabled',
      'selfRegistrationEnabled',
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
      'selfRegistrationEnabled',
      'registrationMode',
      'createdAt',
      'updatedAt',
    ],
  );
  return SetScopeRegistrationModeCommandOutput$Response(
    id: json['id'] as String?,
    name: json['name'] as String?,
    description: json['description'] as String?,
    googleSignInEnabled: json['googleSignInEnabled'] as bool?,
    selfRegistrationEnabled: json['selfRegistrationEnabled'] as bool?,
    registrationMode:
        SetScopeRegistrationModeCommandOutput$Response._read_registrationMode(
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
    createdAt: SetScopeRegistrationModeCommandOutput$Response._read_createdAt(
      json['createdAt'],
    ),
    updatedAt: SetScopeRegistrationModeCommandOutput$Response._read_updatedAt(
      json['updatedAt'],
    ),
  );
}

Map<String, dynamic> _$SetScopeRegistrationModeCommandOutput$ResponseToJson(
  SetScopeRegistrationModeCommandOutput$Response instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'name': ?instance.name,
  'description': ?instance.description,
  'googleSignInEnabled': ?instance.googleSignInEnabled,
  'selfRegistrationEnabled': ?instance.selfRegistrationEnabled,
  'registrationMode':
      ?SetScopeRegistrationModeCommandOutput$Response._write_registrationMode(
        instance.registrationMode,
      ),
  'emailVerificationUrl': ?instance.emailVerificationUrl,
  'passwordResetUrl': ?instance.passwordResetUrl,
  'registrationInvitationUrl': ?instance.registrationInvitationUrl,
  'senderAddress': ?instance.senderAddress,
  'senderName': ?instance.senderName,
  'ownerIds': ?instance.ownerIds,
  'createdAt': ?SetScopeRegistrationModeCommandOutput$Response._write_createdAt(
    instance.createdAt,
  ),
  'updatedAt': ?SetScopeRegistrationModeCommandOutput$Response._write_updatedAt(
    instance.updatedAt,
  ),
};
