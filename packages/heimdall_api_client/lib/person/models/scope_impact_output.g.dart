// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'scope_impact_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ScopeImpactOutput _$ScopeImpactOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const ['id', 'name', 'users', 'applications', 'otherOwners'],
    disallowNullValues: const ['id', 'users', 'applications'],
  );
  return ScopeImpactOutput(
    id: json['id'] as String?,
    name: json['name'] as String?,
    users: ScopeImpactOutput._read_users(json['users']),
    applications: ScopeImpactOutput._read_applications(json['applications']),
    otherOwners: (json['otherOwners'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
  );
}

Map<String, dynamic> _$ScopeImpactOutputToJson(
  ScopeImpactOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'name': ?instance.name,
  'users': ?ScopeImpactOutput._write_users(instance.users),
  'applications': ?ScopeImpactOutput._write_applications(instance.applications),
  'otherOwners': ?instance.otherOwners,
};
