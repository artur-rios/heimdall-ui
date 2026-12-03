// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'register_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegisterCommandOutput _$RegisterCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['personId']);
  return RegisterCommandOutput(personId: json['personId'] as String?);
}

Map<String, dynamic> _$RegisterCommandOutputToJson(
  RegisterCommandOutput instance,
) => <String, dynamic>{'personId': ?instance.personId};
