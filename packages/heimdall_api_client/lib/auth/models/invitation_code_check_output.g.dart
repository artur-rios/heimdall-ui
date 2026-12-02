// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invitation_code_check_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvitationCodeCheckOutput _$InvitationCodeCheckOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['valid', 'expiresAt'],
    disallowNullValues: const ['valid'],
  );
  return InvitationCodeCheckOutput(
    valid: json['valid'] as bool?,
    expiresAt: InvitationCodeCheckOutput._read_expiresAt(json['expiresAt']),
  );
}

Map<String, dynamic> _$InvitationCodeCheckOutputToJson(
  InvitationCodeCheckOutput instance,
) => <String, dynamic>{
  'valid': ?instance.valid,
  'expiresAt': ?InvitationCodeCheckOutput._write_expiresAt(instance.expiresAt),
};
