// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'change_plan_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChangePlanCommand _$ChangePlanCommandFromJson(Map<String, dynamic> json) {
  $checkKeys(json, allowedKeys: const ['plan', 'cycle']);
  return ChangePlanCommand(
    plan: json['plan'] as String?,
    cycle: json['cycle'] as String?,
  );
}

Map<String, dynamic> _$ChangePlanCommandToJson(ChangePlanCommand instance) =>
    <String, dynamic>{'plan': ?instance.plan, 'cycle': ?instance.cycle};
