// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_scope_registration_mode_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetScopeRegistrationModeCommand _$SetScopeRegistrationModeCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['mode']);
  return SetScopeRegistrationModeCommand(
    mode: SetScopeRegistrationModeCommand._read_mode(json['mode']),
  );
}

Map<String, dynamic> _$SetScopeRegistrationModeCommandToJson(
  SetScopeRegistrationModeCommand instance,
) => <String, dynamic>{
  'mode': ?SetScopeRegistrationModeCommand._write_mode(instance.mode),
};
