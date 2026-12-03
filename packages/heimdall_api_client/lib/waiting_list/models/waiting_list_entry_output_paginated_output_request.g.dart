// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'waiting_list_entry_output_paginated_output_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WaitingListEntryOutputPaginatedOutput$Request
_$WaitingListEntryOutputPaginatedOutput$RequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    allowedKeys: const [
      'messages',
      'errors',
      'timestamp',
      'data',
      'pageNumber',
      'pageSize',
      'totalItems',
      'nextPageToken',
    ],
    disallowNullValues: const [
      'timestamp',
      'pageNumber',
      'pageSize',
      'totalItems',
    ],
  );
  return WaitingListEntryOutputPaginatedOutput$Request(
    messages: (json['messages'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    errors: (json['errors'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    timestamp: WaitingListEntryOutputPaginatedOutput$Request._read_timestamp(
      json['timestamp'],
    ),
    data: (json['data'] as List<dynamic>?)
        ?.map((e) => WaitingListEntryOutput.fromJson(e as Map<String, dynamic>))
        .toList(),
    pageNumber: WaitingListEntryOutputPaginatedOutput$Request._read_pageNumber(
      json['pageNumber'],
    ),
    pageSize: WaitingListEntryOutputPaginatedOutput$Request._read_pageSize(
      json['pageSize'],
    ),
    totalItems: WaitingListEntryOutputPaginatedOutput$Request._read_totalItems(
      json['totalItems'],
    ),
    nextPageToken: json['nextPageToken'] as String?,
  );
}

Map<String, dynamic> _$WaitingListEntryOutputPaginatedOutput$RequestToJson(
  WaitingListEntryOutputPaginatedOutput$Request instance,
) => <String, dynamic>{
  'messages': ?instance.messages,
  'errors': ?instance.errors,
  'timestamp': ?WaitingListEntryOutputPaginatedOutput$Request._write_timestamp(
    instance.timestamp,
  ),
  'data': ?instance.data?.map((e) => e.toJson()).toList(),
  'pageNumber':
      ?WaitingListEntryOutputPaginatedOutput$Request._write_pageNumber(
        instance.pageNumber,
      ),
  'pageSize': ?WaitingListEntryOutputPaginatedOutput$Request._write_pageSize(
    instance.pageSize,
  ),
  'totalItems':
      ?WaitingListEntryOutputPaginatedOutput$Request._write_totalItems(
        instance.totalItems,
      ),
  'nextPageToken': ?instance.nextPageToken,
};
