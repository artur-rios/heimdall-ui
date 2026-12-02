// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_heimdall_registration_mode_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetHeimdallRegistrationModeCommand _$SetHeimdallRegistrationModeCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['mode']);
  return SetHeimdallRegistrationModeCommand(
    mode: SetHeimdallRegistrationModeCommand._read_mode(json['mode']),
  );
}

Map<String, dynamic> _$SetHeimdallRegistrationModeCommandToJson(
  SetHeimdallRegistrationModeCommand instance,
) => <String, dynamic>{
  'mode': ?SetHeimdallRegistrationModeCommand._write_mode(instance.mode),
};
