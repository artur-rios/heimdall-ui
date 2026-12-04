// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'grant_complimentary_plan_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GrantComplimentaryPlanCommand _$GrantComplimentaryPlanCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['plan', 'until']);
  return GrantComplimentaryPlanCommand(
    plan: json['plan'] as String?,
    until: GrantComplimentaryPlanCommand._read_until(json['until']),
  );
}

Map<String, dynamic> _$GrantComplimentaryPlanCommandToJson(
  GrantComplimentaryPlanCommand instance,
) => <String, dynamic>{
  'plan': ?instance.plan,
  'until': ?GrantComplimentaryPlanCommand._write_until(instance.until),
};
