// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deletion_impact_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DeletionImpactOutput _$DeletionImpactOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const ['deleted', 'frozen', 'blocking', 'subscriptionBlocks'],
    disallowNullValues: const ['subscriptionBlocks'],
  );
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
    subscriptionBlocks: json['subscriptionBlocks'] as bool?,
  );
}

Map<String, dynamic> _$DeletionImpactOutputToJson(
  DeletionImpactOutput instance,
) => <String, dynamic>{
  'deleted': ?instance.deleted?.map((e) => e.toJson()).toList(),
  'frozen': ?instance.frozen?.map((e) => e.toJson()).toList(),
  'blocking': ?instance.blocking?.map((e) => e.toJson()).toList(),
  'subscriptionBlocks': ?instance.subscriptionBlocks,
};
