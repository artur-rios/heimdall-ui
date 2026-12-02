// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'about_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AboutResponse _$AboutResponseFromJson(Map<String, dynamic> json) {
  $checkKeys(json, allowedKeys: const ['version']);
  return AboutResponse(version: json['version'] as String?);
}

Map<String, dynamic> _$AboutResponseToJson(AboutResponse instance) =>
    <String, dynamic>{'version': ?instance.version};
