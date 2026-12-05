// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'price_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PriceOutput _$PriceOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const ['amount', 'currencyCode'],
    disallowNullValues: const ['amount'],
  );
  return PriceOutput(
    amount: PriceOutput._read_amount(json['amount']),
    currencyCode: json['currencyCode'] as String?,
  );
}

Map<String, dynamic> _$PriceOutputToJson(PriceOutput instance) =>
    <String, dynamic>{
      'amount': ?PriceOutput._write_amount(instance.amount),
      'currencyCode': ?instance.currencyCode,
    };
