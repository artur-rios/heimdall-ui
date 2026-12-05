// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'checkout_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CheckoutCommandOutput _$CheckoutCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['id', 'checkoutUrl'],
    disallowNullValues: const ['id'],
  );
  return CheckoutCommandOutput(
    id: json['id'] as String?,
    checkoutUrl: json['checkoutUrl'] as String?,
  );
}

Map<String, dynamic> _$CheckoutCommandOutputToJson(
  CheckoutCommandOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'checkoutUrl': ?instance.checkoutUrl,
};
