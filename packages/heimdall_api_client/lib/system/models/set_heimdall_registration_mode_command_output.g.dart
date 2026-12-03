// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_heimdall_registration_mode_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetHeimdallRegistrationModeCommandOutput
_$SetHeimdallRegistrationModeCommandOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const ['mode', 'updatedAt'],
    disallowNullValues: const ['mode', 'updatedAt'],
  );
  return SetHeimdallRegistrationModeCommandOutput(
    mode: SetHeimdallRegistrationModeCommandOutput._read_mode(json['mode']),
    updatedAt: SetHeimdallRegistrationModeCommandOutput._read_updatedAt(
      json['updatedAt'],
    ),
  );
}

Map<String, dynamic> _$SetHeimdallRegistrationModeCommandOutputToJson(
  SetHeimdallRegistrationModeCommandOutput instance,
) => <String, dynamic>{
  'mode': ?SetHeimdallRegistrationModeCommandOutput._write_mode(instance.mode),
  'updatedAt': ?SetHeimdallRegistrationModeCommandOutput._write_updatedAt(
    instance.updatedAt,
  ),
};
