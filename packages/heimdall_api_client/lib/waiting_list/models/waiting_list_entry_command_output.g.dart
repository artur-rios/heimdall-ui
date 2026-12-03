// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'waiting_list_entry_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WaitingListEntryCommandOutput _$WaitingListEntryCommandOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['id'], disallowNullValues: const ['id']);
  return WaitingListEntryCommandOutput(id: json['id'] as String?);
}

Map<String, dynamic> _$WaitingListEntryCommandOutputToJson(
  WaitingListEntryCommandOutput instance,
) => <String, dynamic>{'id': ?instance.id};
