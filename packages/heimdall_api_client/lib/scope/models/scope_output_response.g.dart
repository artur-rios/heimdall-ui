// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'scope_output_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ScopeOutput$Response _$ScopeOutput$ResponseFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const [
      'id',
      'name',
      'description',
      'googleSignInEnabled',
      'selfRegistrationEnabled',
      'registrationMode',
      'defaultLegalBasis',
      'privacyNoticeUri',
      'emailVerificationUrl',
      'passwordResetUrl',
      'registrationInvitationUrl',
      'senderAddress',
      'senderName',
      'isDeleted',
      'ownerIds',
      'customerAccountId',
      'customerAccountFrozen',
      'customerAccountSuspended',
      'createdAt',
      'updatedAt',
    ],
    disallowNullValues: const [
      'id',
      'googleSignInEnabled',
      'selfRegistrationEnabled',
      'registrationMode',
      'isDeleted',
      'customerAccountFrozen',
      'customerAccountSuspended',
      'createdAt',
      'updatedAt',
    ],
  );
  return ScopeOutput$Response(
    id: json['id'] as String?,
    name: json['name'] as String?,
    description: json['description'] as String?,
    googleSignInEnabled: json['googleSignInEnabled'] as bool?,
    selfRegistrationEnabled: json['selfRegistrationEnabled'] as bool?,
    registrationMode: ScopeOutput$Response._read_registrationMode(
      json['registrationMode'],
    ),
    defaultLegalBasis: ScopeOutput$Response._read_defaultLegalBasis(
      json['defaultLegalBasis'],
    ),
    privacyNoticeUri: json['privacyNoticeUri'] as String?,
    emailVerificationUrl: json['emailVerificationUrl'] as String?,
    passwordResetUrl: json['passwordResetUrl'] as String?,
    registrationInvitationUrl: json['registrationInvitationUrl'] as String?,
    senderAddress: json['senderAddress'] as String?,
    senderName: json['senderName'] as String?,
    isDeleted: json['isDeleted'] as bool?,
    ownerIds: (json['ownerIds'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    customerAccountId: json['customerAccountId'] as String?,
    customerAccountFrozen: json['customerAccountFrozen'] as bool?,
    customerAccountSuspended: json['customerAccountSuspended'] as bool?,
    createdAt: ScopeOutput$Response._read_createdAt(json['createdAt']),
    updatedAt: ScopeOutput$Response._read_updatedAt(json['updatedAt']),
  );
}

Map<String, dynamic> _$ScopeOutput$ResponseToJson(
  ScopeOutput$Response instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'name': ?instance.name,
  'description': ?instance.description,
  'googleSignInEnabled': ?instance.googleSignInEnabled,
  'selfRegistrationEnabled': ?instance.selfRegistrationEnabled,
  'registrationMode': ?ScopeOutput$Response._write_registrationMode(
    instance.registrationMode,
  ),
  'defaultLegalBasis': ?ScopeOutput$Response._write_defaultLegalBasis(
    instance.defaultLegalBasis,
  ),
  'privacyNoticeUri': ?instance.privacyNoticeUri,
  'emailVerificationUrl': ?instance.emailVerificationUrl,
  'passwordResetUrl': ?instance.passwordResetUrl,
  'registrationInvitationUrl': ?instance.registrationInvitationUrl,
  'senderAddress': ?instance.senderAddress,
  'senderName': ?instance.senderName,
  'isDeleted': ?instance.isDeleted,
  'ownerIds': ?instance.ownerIds,
  'customerAccountId': ?instance.customerAccountId,
  'customerAccountFrozen': ?instance.customerAccountFrozen,
  'customerAccountSuspended': ?instance.customerAccountSuspended,
  'createdAt': ?ScopeOutput$Response._write_createdAt(instance.createdAt),
  'updatedAt': ?ScopeOutput$Response._write_updatedAt(instance.updatedAt),
};
