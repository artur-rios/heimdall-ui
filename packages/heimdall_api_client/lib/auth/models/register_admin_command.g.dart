// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'register_admin_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegisterAdminCommand _$RegisterAdminCommandFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const ['name', 'email', 'password', 'invitationCode'],
  );
  return RegisterAdminCommand(
    name: json['name'] as String?,
    email: json['email'] as String?,
    password: json['password'] as String?,
    invitationCode: json['invitationCode'] as String?,
  );
}

Map<String, dynamic> _$RegisterAdminCommandToJson(
  RegisterAdminCommand instance,
) => <String, dynamic>{
  'name': ?instance.name,
  'email': ?instance.email,
  'password': ?instance.password,
  'invitationCode': ?instance.invitationCode,
};
