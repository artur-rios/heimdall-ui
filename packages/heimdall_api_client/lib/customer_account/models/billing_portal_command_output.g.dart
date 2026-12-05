// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'billing_portal_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BillingPortalCommandOutput _$BillingPortalCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['id', 'url'],
    disallowNullValues: const ['id'],
  );
  return BillingPortalCommandOutput(
    id: json['id'] as String?,
    url: json['url'] as String?,
  );
}

Map<String, dynamic> _$BillingPortalCommandOutputToJson(
  BillingPortalCommandOutput instance,
) => <String, dynamic>{'id': ?instance.id, 'url': ?instance.url};
