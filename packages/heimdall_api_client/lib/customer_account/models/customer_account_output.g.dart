// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_account_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerAccountOutput _$CustomerAccountOutputFromJson(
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
      'billingCycle',
      'currentPeriodEndsAt',
      'cancelsAtPeriodEnd',
      'graceEndsAt',
      'subscribed',
      'suspendedAt',
      'deletionDueAt',
      'lapseCause',
      'pendingCheckout',
      'pendingCheckoutAt',
      'createdAt',
    ],
    disallowNullValues: const [
      'id',
      'scopes',
      'users',
      'complimentary',
      'cancelsAtPeriodEnd',
      'subscribed',
      'pendingCheckout',
      'createdAt',
    ],
  );
  return CustomerAccountOutput(
    id: json['id'] as String?,
    personId: json['personId'] as String?,
    name: json['name'] as String?,
    email: json['email'] as String?,
    status: json['status'] as String?,
    plan: json['plan'] as String?,
    planName: json['planName'] as String?,
    maxScopes: CustomerAccountOutput._read_maxScopes(json['maxScopes']),
    maxUsers: CustomerAccountOutput._read_maxUsers(json['maxUsers']),
    scopes: CustomerAccountOutput._read_scopes(json['scopes']),
    users: CustomerAccountOutput._read_users(json['users']),
    complimentary: json['complimentary'] as bool?,
    complimentaryUntil: CustomerAccountOutput._read_complimentaryUntil(
      json['complimentaryUntil'],
    ),
    billingCycle: json['billingCycle'] as String?,
    currentPeriodEndsAt: CustomerAccountOutput._read_currentPeriodEndsAt(
      json['currentPeriodEndsAt'],
    ),
    cancelsAtPeriodEnd: json['cancelsAtPeriodEnd'] as bool?,
    graceEndsAt: CustomerAccountOutput._read_graceEndsAt(json['graceEndsAt']),
    subscribed: json['subscribed'] as bool?,
    suspendedAt: CustomerAccountOutput._read_suspendedAt(json['suspendedAt']),
    deletionDueAt: CustomerAccountOutput._read_deletionDueAt(
      json['deletionDueAt'],
    ),
    lapseCause: json['lapseCause'] as String?,
    pendingCheckout: json['pendingCheckout'] as bool?,
    pendingCheckoutAt: CustomerAccountOutput._read_pendingCheckoutAt(
      json['pendingCheckoutAt'],
    ),
    createdAt: CustomerAccountOutput._read_createdAt(json['createdAt']),
  );
}

Map<String, dynamic> _$CustomerAccountOutputToJson(
  CustomerAccountOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'personId': ?instance.personId,
  'name': ?instance.name,
  'email': ?instance.email,
  'status': ?instance.status,
  'plan': ?instance.plan,
  'planName': ?instance.planName,
  'maxScopes': ?CustomerAccountOutput._write_maxScopes(instance.maxScopes),
  'maxUsers': ?CustomerAccountOutput._write_maxUsers(instance.maxUsers),
  'scopes': ?CustomerAccountOutput._write_scopes(instance.scopes),
  'users': ?CustomerAccountOutput._write_users(instance.users),
  'complimentary': ?instance.complimentary,
  'complimentaryUntil': ?CustomerAccountOutput._write_complimentaryUntil(
    instance.complimentaryUntil,
  ),
  'billingCycle': ?instance.billingCycle,
  'currentPeriodEndsAt': ?CustomerAccountOutput._write_currentPeriodEndsAt(
    instance.currentPeriodEndsAt,
  ),
  'cancelsAtPeriodEnd': ?instance.cancelsAtPeriodEnd,
  'graceEndsAt': ?CustomerAccountOutput._write_graceEndsAt(
    instance.graceEndsAt,
  ),
  'subscribed': ?instance.subscribed,
  'suspendedAt': ?CustomerAccountOutput._write_suspendedAt(
    instance.suspendedAt,
  ),
  'deletionDueAt': ?CustomerAccountOutput._write_deletionDueAt(
    instance.deletionDueAt,
  ),
  'lapseCause': ?instance.lapseCause,
  'pendingCheckout': ?instance.pendingCheckout,
  'pendingCheckoutAt': ?CustomerAccountOutput._write_pendingCheckoutAt(
    instance.pendingCheckoutAt,
  ),
  'createdAt': ?CustomerAccountOutput._write_createdAt(instance.createdAt),
};
