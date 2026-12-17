// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invitation_send_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvitationSendResult _$InvitationSendResultFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const [
      'email',
      'outcome',
      'invitationId',
      'expiresAt',
      'code',
    ],
    disallowNullValues: const ['outcome'],
  );
  return InvitationSendResult(
    email: json['email'] as String?,
    outcome: InvitationSendResult._read_outcome(json['outcome']),
    invitationId: json['invitationId'] as String?,
    expiresAt: InvitationSendResult._read_expiresAt(json['expiresAt']),
    code: json['code'] as String?,
  );
}

Map<String, dynamic> _$InvitationSendResultToJson(
  InvitationSendResult instance,
) => <String, dynamic>{
  'email': ?instance.email,
  'outcome': ?InvitationSendResult._write_outcome(instance.outcome),
  'invitationId': ?instance.invitationId,
  'expiresAt': ?InvitationSendResult._write_expiresAt(instance.expiresAt),
  'code': ?instance.code,
};
