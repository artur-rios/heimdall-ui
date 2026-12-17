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
      'monthlyPrices',
      'yearlyPrices',
    ],
    disallowNullValues: const ['maxScopes', 'maxUsers'],
  );
  return PlanOutput(
    code: json['code'] as String?,
    name: json['name'] as String?,
    maxScopes: PlanOutput._read_maxScopes(json['maxScopes']),
    maxUsers: PlanOutput._read_maxUsers(json['maxUsers']),
    monthlyPrices: (json['monthlyPrices'] as List<dynamic>?)
        ?.map((e) => PriceOutput.fromJson(e as Map<String, dynamic>))
        .toList(),
    yearlyPrices: (json['yearlyPrices'] as List<dynamic>?)
        ?.map((e) => PriceOutput.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

Map<String, dynamic> _$PlanOutputToJson(PlanOutput instance) =>
    <String, dynamic>{
      'code': ?instance.code,
      'name': ?instance.name,
      'maxScopes': ?PlanOutput._write_maxScopes(instance.maxScopes),
      'maxUsers': ?PlanOutput._write_maxUsers(instance.maxUsers),
      'monthlyPrices': ?instance.monthlyPrices?.map((e) => e.toJson()).toList(),
      'yearlyPrices': ?instance.yearlyPrices?.map((e) => e.toJson()).toList(),
    };
