// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'register_admin_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegisterAdminCommandOutput _$RegisterAdminCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['personId'],
    disallowNullValues: const ['personId'],
  );
  return RegisterAdminCommandOutput(personId: json['personId'] as String?);
}

Map<String, dynamic> _$RegisterAdminCommandOutputToJson(
  RegisterAdminCommandOutput instance,
) => <String, dynamic>{'personId': ?instance.personId};
