// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'scope_output_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ScopeOutput$Request _$ScopeOutput$RequestFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const [
      'id',
      'name',
      'description',
      'googleSignInEnabled',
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
      'registrationMode',
      'isDeleted',
      'customerAccountFrozen',
      'customerAccountSuspended',
      'createdAt',
      'updatedAt',
    ],
  );
  return ScopeOutput$Request(
    id: json['id'] as String?,
    name: json['name'] as String?,
    description: json['description'] as String?,
    googleSignInEnabled: json['googleSignInEnabled'] as bool?,
    registrationMode: ScopeOutput$Request._read_registrationMode(
      json['registrationMode'],
    ),
    defaultLegalBasis: ScopeOutput$Request._read_defaultLegalBasis(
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
    createdAt: ScopeOutput$Request._read_createdAt(json['createdAt']),
    updatedAt: ScopeOutput$Request._read_updatedAt(json['updatedAt']),
  );
}

Map<String, dynamic> _$ScopeOutput$RequestToJson(
  ScopeOutput$Request instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'name': ?instance.name,
  'description': ?instance.description,
  'googleSignInEnabled': ?instance.googleSignInEnabled,
  'registrationMode': ?ScopeOutput$Request._write_registrationMode(
    instance.registrationMode,
  ),
  'defaultLegalBasis': ?ScopeOutput$Request._write_defaultLegalBasis(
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
  'createdAt': ?ScopeOutput$Request._write_createdAt(instance.createdAt),
  'updatedAt': ?ScopeOutput$Request._write_updatedAt(instance.updatedAt),
};
