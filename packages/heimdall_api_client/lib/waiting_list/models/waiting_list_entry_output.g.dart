// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'waiting_list_entry_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WaitingListEntryOutput _$WaitingListEntryOutputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const ['id', 'email', 'joinedAt', 'confirmedAt', 'invitedAt'],
    disallowNullValues: const ['id', 'joinedAt'],
  );
  return WaitingListEntryOutput(
    id: json['id'] as String?,
    email: json['email'] as String?,
    joinedAt: WaitingListEntryOutput._read_joinedAt(json['joinedAt']),
    confirmedAt: WaitingListEntryOutput._read_confirmedAt(json['confirmedAt']),
    invitedAt: WaitingListEntryOutput._read_invitedAt(json['invitedAt']),
  );
}

Map<String, dynamic> _$WaitingListEntryOutputToJson(
  WaitingListEntryOutput instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'email': ?instance.email,
  'joinedAt': ?WaitingListEntryOutput._write_joinedAt(instance.joinedAt),
  'confirmedAt': ?WaitingListEntryOutput._write_confirmedAt(
    instance.confirmedAt,
  ),
  'invitedAt': ?WaitingListEntryOutput._write_invitedAt(instance.invitedAt),
};
