// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'confirm_waiting_list_entry_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ConfirmWaitingListEntryCommand _$ConfirmWaitingListEntryCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['token']);
  return ConfirmWaitingListEntryCommand(token: json['token'] as String?);
}

Map<String, dynamic> _$ConfirmWaitingListEntryCommandToJson(
  ConfirmWaitingListEntryCommand instance,
) => <String, dynamic>{'token': ?instance.token};
