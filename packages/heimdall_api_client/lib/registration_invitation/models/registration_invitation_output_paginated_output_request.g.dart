// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'registration_invitation_output_paginated_output_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegistrationInvitationOutputPaginatedOutput$Request
_$RegistrationInvitationOutputPaginatedOutput$RequestFromJson(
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
  return RegistrationInvitationOutputPaginatedOutput$Request(
    messages: (json['messages'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    errors: (json['errors'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    timestamp:
        RegistrationInvitationOutputPaginatedOutput$Request._read_timestamp(
          json['timestamp'],
        ),
    data: (json['data'] as List<dynamic>?)
        ?.map(
          (e) =>
              RegistrationInvitationOutput.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    pageNumber:
        RegistrationInvitationOutputPaginatedOutput$Request._read_pageNumber(
          json['pageNumber'],
        ),
    pageSize:
        RegistrationInvitationOutputPaginatedOutput$Request._read_pageSize(
          json['pageSize'],
        ),
    totalItems:
        RegistrationInvitationOutputPaginatedOutput$Request._read_totalItems(
          json['totalItems'],
        ),
    nextPageToken: json['nextPageToken'] as String?,
  );
}

Map<String, dynamic>
_$RegistrationInvitationOutputPaginatedOutput$RequestToJson(
  RegistrationInvitationOutputPaginatedOutput$Request instance,
) => <String, dynamic>{
  'messages': ?instance.messages,
  'errors': ?instance.errors,
  'timestamp':
      ?RegistrationInvitationOutputPaginatedOutput$Request._write_timestamp(
        instance.timestamp,
      ),
  'data': ?instance.data?.map((e) => e.toJson()).toList(),
  'pageNumber':
      ?RegistrationInvitationOutputPaginatedOutput$Request._write_pageNumber(
        instance.pageNumber,
      ),
  'pageSize':
      ?RegistrationInvitationOutputPaginatedOutput$Request._write_pageSize(
        instance.pageSize,
      ),
  'totalItems':
      ?RegistrationInvitationOutputPaginatedOutput$Request._write_totalItems(
        instance.totalItems,
      ),
  'nextPageToken': ?instance.nextPageToken,
};
