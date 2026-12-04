// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'move_scope_to_customer_account_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MoveScopeToCustomerAccountCommandOutput
_$MoveScopeToCustomerAccountCommandOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const ['id', 'name', 'customerAccountId'],
    disallowNullValues: const ['id', 'customerAccountId'],
  );
  return MoveScopeToCustomerAccountCommandOutput(
    id: json['id'] as String?,
    name: json['name'] as String?,
    customerAccountId: json['customerAccountId'] as String?,
  );
}

Map<String, dynamic> _$MoveScopeToCustomerAccountCommandOutputToJson(
  MoveScopeToCustomerAccountCommandOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'name': ?instance.name,
  'customerAccountId': ?instance.customerAccountId,
};
