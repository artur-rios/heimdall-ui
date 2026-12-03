// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'join_waiting_list_command.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

JoinWaitingListCommand _$JoinWaitingListCommandFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, allowedKeys: const ['email']);
  return JoinWaitingListCommand(email: json['email'] as String?);
}

Map<String, dynamic> _$JoinWaitingListCommandToJson(
  JoinWaitingListCommand instance,
) => <String, dynamic>{'email': ?instance.email};
