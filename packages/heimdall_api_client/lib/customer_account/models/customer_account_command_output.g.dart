// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_account_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerAccountCommandOutput _$CustomerAccountCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const [
      'id',
      'personId',
      'name',
      'email',
      'status',
      'plan',
      'planName',
      'maxScopes',
      'maxUsers',
      'scopes',
      'users',
      'complimentary',
      'complimentaryUntil',
      'createdAt',
    ],
    disallowNullValues: const [
      'id',
      'scopes',
      'users',
      'complimentary',
      'createdAt',
    ],
  );
  return CustomerAccountCommandOutput(
    id: json['id'] as String?,
    personId: json['personId'] as String?,
    name: json['name'] as String?,
    email: json['email'] as String?,
    status: json['status'] as String?,
    plan: json['plan'] as String?,
    planName: json['planName'] as String?,
    maxScopes: CustomerAccountCommandOutput._read_maxScopes(json['maxScopes']),
    maxUsers: CustomerAccountCommandOutput._read_maxUsers(json['maxUsers']),
    scopes: CustomerAccountCommandOutput._read_scopes(json['scopes']),
    users: CustomerAccountCommandOutput._read_users(json['users']),
    complimentary: json['complimentary'] as bool?,
    complimentaryUntil: CustomerAccountCommandOutput._read_complimentaryUntil(
      json['complimentaryUntil'],
    ),
    createdAt: CustomerAccountCommandOutput._read_createdAt(json['createdAt']),
  );
}

Map<String, dynamic> _$CustomerAccountCommandOutputToJson(
  CustomerAccountCommandOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'personId': ?instance.personId,
  'name': ?instance.name,
  'email': ?instance.email,
  'status': ?instance.status,
  'plan': ?instance.plan,
  'planName': ?instance.planName,
  'maxScopes': ?CustomerAccountCommandOutput._write_maxScopes(
    instance.maxScopes,
  ),
  'maxUsers': ?CustomerAccountCommandOutput._write_maxUsers(instance.maxUsers),
  'scopes': ?CustomerAccountCommandOutput._write_scopes(instance.scopes),
  'users': ?CustomerAccountCommandOutput._write_users(instance.users),
  'complimentary': ?instance.complimentary,
  'complimentaryUntil': ?CustomerAccountCommandOutput._write_complimentaryUntil(
    instance.complimentaryUntil,
  ),
  'createdAt': ?CustomerAccountCommandOutput._write_createdAt(
    instance.createdAt,
  ),
};
