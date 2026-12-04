// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'move_scope_to_customer_account_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MoveScopeToCustomerAccountCommand _$MoveScopeToCustomerAccountCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['accountId'],
    disallowNullValues: const ['accountId'],
  );
  return MoveScopeToCustomerAccountCommand(
    accountId: json['accountId'] as String?,
  );
}

Map<String, dynamic> _$MoveScopeToCustomerAccountCommandToJson(
  MoveScopeToCustomerAccountCommand instance,
) => <String, dynamic>{'accountId': ?instance.accountId};
