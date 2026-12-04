// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deletion_impact_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DeletionImpactOutput _$DeletionImpactOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(json, allowedKeys: const ['deleted', 'frozen', 'blocking']);
  return DeletionImpactOutput(
    deleted: (json['deleted'] as List<dynamic>?)
        ?.map((e) => ScopeImpactOutput.fromJson(e as Map<String, dynamic>))
        .toList(),
    frozen: (json['frozen'] as List<dynamic>?)
        ?.map((e) => ScopeImpactOutput.fromJson(e as Map<String, dynamic>))
        .toList(),
    blocking: (json['blocking'] as List<dynamic>?)
        ?.map((e) => ScopeImpactOutput.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

Map<String, dynamic> _$DeletionImpactOutputToJson(
  DeletionImpactOutput instance,
) => <String, dynamic>{
  'deleted': ?instance.deleted?.map((e) => e.toJson()).toList(),
  'frozen': ?instance.frozen?.map((e) => e.toJson()).toList(),
  'blocking': ?instance.blocking?.map((e) => e.toJson()).toList(),
};
