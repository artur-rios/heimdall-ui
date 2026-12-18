// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'password_recovery_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PasswordRecoveryCommand _$PasswordRecoveryCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['email', 'scopeId', 'scopeAdmin'],
    disallowNullValues: const ['scopeAdmin'],
  );
  return PasswordRecoveryCommand(
    email: json['email'] as String?,
    scopeId: json['scopeId'] as String?,
    scopeAdmin: json['scopeAdmin'] as bool?,
  );
}

Map<String, dynamic> _$PasswordRecoveryCommandToJson(
  PasswordRecoveryCommand instance,
) => <String, dynamic>{
  'email': ?instance.email,
  'scopeId': ?instance.scopeId,
  'scopeAdmin': ?instance.scopeAdmin,
};
