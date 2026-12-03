// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'heimdall_registration_mode_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HeimdallRegistrationModeOutput _$HeimdallRegistrationModeOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['mode', 'updatedAt'],
    disallowNullValues: const ['mode', 'updatedAt'],
  );
  return HeimdallRegistrationModeOutput(
    mode: HeimdallRegistrationModeOutput._read_mode(json['mode']),
    updatedAt: HeimdallRegistrationModeOutput._read_updatedAt(
      json['updatedAt'],
    ),
  );
}

Map<String, dynamic> _$HeimdallRegistrationModeOutputToJson(
  HeimdallRegistrationModeOutput instance,
) => <String, dynamic>{
  'mode': ?HeimdallRegistrationModeOutput._write_mode(instance.mode),
  'updatedAt': ?HeimdallRegistrationModeOutput._write_updatedAt(
    instance.updatedAt,
  ),
};
