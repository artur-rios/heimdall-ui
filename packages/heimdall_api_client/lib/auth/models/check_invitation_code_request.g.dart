// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'check_invitation_code_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CheckInvitationCodeRequest _$CheckInvitationCodeRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['code', 'scopeId', 'kind']);
  return CheckInvitationCodeRequest(
    code: json['code'] as String?,
    scopeId: json['scopeId'] as String?,
    kind: json['kind'] as String?,
  );
}

Map<String, dynamic> _$CheckInvitationCodeRequestToJson(
  CheckInvitationCodeRequest instance,
) => <String, dynamic>{
  'code': ?instance.code,
  'scopeId': ?instance.scopeId,
  'kind': ?instance.kind,
};
