// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plan_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlanOutput _$PlanOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const [
      'code',
      'name',
      'maxScopes',
      'maxUsers',
      'monthlyPrice',
      'yearlyPrice',
    ],
    disallowNullValues: const ['maxScopes', 'maxUsers'],
  );
  return PlanOutput(
    code: json['code'] as String?,
    name: json['name'] as String?,
    maxScopes: PlanOutput._read_maxScopes(json['maxScopes']),
    maxUsers: PlanOutput._read_maxUsers(json['maxUsers']),
    monthlyPrice: json['monthlyPrice'] == null
        ? null
        : PriceOutput.fromJson(json['monthlyPrice'] as Map<String, dynamic>),
    yearlyPrice: json['yearlyPrice'] == null
        ? null
        : PriceOutput.fromJson(json['yearlyPrice'] as Map<String, dynamic>),
  );
}

Map<String, dynamic> _$PlanOutputToJson(PlanOutput instance) =>
    <String, dynamic>{
      'code': ?instance.code,
      'name': ?instance.name,
      'maxScopes': ?PlanOutput._write_maxScopes(instance.maxScopes),
      'maxUsers': ?PlanOutput._write_maxUsers(instance.maxUsers),
      'monthlyPrice': ?instance.monthlyPrice?.toJson(),
      'yearlyPrice': ?instance.yearlyPrice?.toJson(),
    };
