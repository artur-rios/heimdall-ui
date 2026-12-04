// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'register_customer_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegisterCustomerCommandOutput _$RegisterCustomerCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['personId'],
    disallowNullValues: const ['personId'],
  );
  return RegisterCustomerCommandOutput(personId: json['personId'] as String?);
}

Map<String, dynamic> _$RegisterCustomerCommandOutputToJson(
  RegisterCustomerCommandOutput instance,
) => <String, dynamic>{'personId': ?instance.personId};
