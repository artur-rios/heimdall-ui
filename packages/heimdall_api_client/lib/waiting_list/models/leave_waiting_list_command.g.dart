// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'leave_waiting_list_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LeaveWaitingListCommand _$LeaveWaitingListCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['token']);
  return LeaveWaitingListCommand(token: json['token'] as String?);
}

Map<String, dynamic> _$LeaveWaitingListCommandToJson(
  LeaveWaitingListCommand instance,
) => <String, dynamic>{'token': ?instance.token};
