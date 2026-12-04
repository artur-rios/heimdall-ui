// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'register_customer_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegisterCustomerCommand _$RegisterCustomerCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['name', 'email', 'password', 'invitationCode'],
  );
  return RegisterCustomerCommand(
    name: json['name'] as String?,
    email: json['email'] as String?,
    password: json['password'] as String?,
    invitationCode: json['invitationCode'] as String?,
  );
}

Map<String, dynamic> _$RegisterCustomerCommandToJson(
  RegisterCustomerCommand instance,
) => <String, dynamic>{
  'name': ?instance.name,
  'email': ?instance.email,
  'password': ?instance.password,
  'invitationCode': ?instance.invitationCode,
};
