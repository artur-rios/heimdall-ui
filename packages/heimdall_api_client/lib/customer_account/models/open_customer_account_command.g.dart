// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'open_customer_account_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

OpenCustomerAccountCommand _$OpenCustomerAccountCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['personId', 'plan', 'until'],
    disallowNullValues: const ['personId'],
  );
  return OpenCustomerAccountCommand(
    personId: json['personId'] as String?,
    plan: json['plan'] as String?,
    until: OpenCustomerAccountCommand._read_until(json['until']),
  );
}

Map<String, dynamic> _$OpenCustomerAccountCommandToJson(
  OpenCustomerAccountCommand instance,
) => <String, dynamic>{
  'personId': ?instance.personId,
  'plan': ?instance.plan,
  'until': ?OpenCustomerAccountCommand._write_until(instance.until),
};
