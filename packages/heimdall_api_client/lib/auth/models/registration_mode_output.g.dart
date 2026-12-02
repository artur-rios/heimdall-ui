// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'registration_mode_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegistrationModeOutput _$RegistrationModeOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['mode'],
    disallowNullValues: const ['mode'],
  );
  return RegistrationModeOutput(
    mode: RegistrationModeOutput._read_mode(json['mode']),
  );
}

Map<String, dynamic> _$RegistrationModeOutputToJson(
  RegistrationModeOutput instance,
) => <String, dynamic>{
  'mode': ?RegistrationModeOutput._write_mode(instance.mode),
};
