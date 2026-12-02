// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'send_registration_invitations_command_output.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SendRegistrationInvitationsCommandOutput
_$SendRegistrationInvitationsCommandOutputFromJson(Map<String, dynamic> json) {
  $checkKeys(json, allowedKeys: const ['results']);
  return SendRegistrationInvitationsCommandOutput(
    results: (json['results'] as List<dynamic>?)
        ?.map((e) => InvitationSendResult.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

Map<String, dynamic> _$SendRegistrationInvitationsCommandOutputToJson(
  SendRegistrationInvitationsCommandOutput instance,
) => <String, dynamic>{
  'results': ?instance.results?.map((e) => e.toJson()).toList(),
};
