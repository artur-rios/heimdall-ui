// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'start_checkout_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StartCheckoutCommand _$StartCheckoutCommandFromJson(Map<String, dynamic> json) {
  $checkKeys(json, allowedKeys: const ['plan', 'cycle']);
  return StartCheckoutCommand(
    plan: json['plan'] as String?,
    cycle: json['cycle'] as String?,
  );
}

Map<String, dynamic> _$StartCheckoutCommandToJson(
  StartCheckoutCommand instance,
) => <String, dynamic>{'plan': ?instance.plan, 'cycle': ?instance.cycle};
