// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'heimdall_registration_mode_output_data_output_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HeimdallRegistrationModeOutputDataOutput$Response
_$HeimdallRegistrationModeOutputDataOutput$ResponseFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['messages', 'errors', 'timestamp', 'success', 'data'],
    disallowNullValues: const ['timestamp', 'success'],
  );
  return HeimdallRegistrationModeOutputDataOutput$Response(
    messages: (json['messages'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    errors: (json['errors'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    timestamp:
        HeimdallRegistrationModeOutputDataOutput$Response._read_timestamp(
          json['timestamp'],
        ),
    success: json['success'] as bool?,
    data: json['data'] == null
        ? null
        : HeimdallRegistrationModeOutput.fromJson(
            json['data'] as Map<String, dynamic>,
          ),
  );
}

Map<String, dynamic> _$HeimdallRegistrationModeOutputDataOutput$ResponseToJson(
  HeimdallRegistrationModeOutputDataOutput$Response instance,
) => <String, dynamic>{
  'messages': ?instance.messages,
  'errors': ?instance.errors,
  'timestamp':
      ?HeimdallRegistrationModeOutputDataOutput$Response._write_timestamp(
        instance.timestamp,
      ),
  'success': ?instance.success,
  'data': ?instance.data?.toJson(),
};
