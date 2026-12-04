import 'package:heimdall_api_client/api.dart' as api;

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../domain/waiting_list_entry.dart';
import '../domain/waiting_list_repository.dart';

/// [WaitingListRepository] over the generated client.
class ApiWaitingListRepository implements WaitingListRepository {
  const ApiWaitingListRepository(this._client);

  final api.WaitingListClient _client;

  @override
  Future<Result<String>> join(String email) => _message(() async {
    final response = await _client.waitingListJoin(
      body: api.JoinWaitingListCommand(email: email),
    );
    return (response.success, response.messages, response.errors);
  });

  @override
  Future<Result<String>> confirm(String token) => _message(() async {
    final response = await _client.waitingListConfirm(
      body: api.ConfirmWaitingListEntryCommand(token: token),
    );
    return (response.success, response.messages, response.errors);
  });

  @override
  Future<Result<String>> leave(String token) => _message(() async {
    final response = await _client.waitingListLeave(
      body: api.LeaveWaitingListCommand(token: token),
    );
    return (response.success, response.messages, response.errors);
  });

  @override
  Future<Result<Page<WaitingListEntry>>> list({
    required int page,
    required int pageSize,
    bool confirmed = true,
    bool? invited,
  }) async {
    try {
      final response = await _client.waitingListList(
        confirmed: confirmed,
        invited: invited,
        pageNumber: page,
        pageSize: pageSize,
      );

      if (response.success != true) {
        return FailureResult<Page<WaitingListEntry>>(
          Failure(
            kind: FailureKind.validation,
            errors: response.errors ?? const <String>[],
          ),
        );
      }

      final items = (response.data ?? const <api.WaitingListEntryOutput>[])
          .map(_entryFrom)
          .toList(growable: false);

      return Success<Page<WaitingListEntry>>(
        Page<WaitingListEntry>(
          items: items,
          pageNumber: response.pageNumber ?? page,
          pageSize: response.pageSize ?? pageSize,
          totalItems: response.totalItems ?? items.length,
          totalPages: response.totalPages ?? 1,
        ),
      );
    } catch (error, stackTrace) {
      return FailureResult<Page<WaitingListEntry>>(
        failureFromRequest(error, stackTrace),
      );
    }
  }

  @override
  Future<Result<void>> remove(String entryId) async {
    try {
      final response = await _client.waitingListRemove(entryId: entryId);

      return response.success == true
          ? const Success<void>(null)
          : FailureResult<void>(
              Failure(
                kind: FailureKind.validation,
                errors: response.errors ?? const <String>[],
              ),
            );
    } catch (error, stackTrace) {
      // A gone entry answers 404; the tab reloads, which it can only do
      // because the kind survives.
      return FailureResult<void>(failureFromRequest(error, stackTrace));
    }
  }

  /// Sends a request whose answer is a message for the person: the first of
  /// the server's messages, shown as given. A refusal (400, or 503 while the
  /// list is closed) keeps the server's errors and its kind.
  Future<Result<String>> _message(
    Future<(bool?, List<String>?, List<String>?)> Function() send,
  ) async {
    try {
      final (success, messages, errors) = await send();

      if (success != true) {
        return FailureResult<String>(
          Failure(
            kind: FailureKind.validation,
            errors: errors ?? const <String>[],
          ),
        );
      }

      final message = messages?.firstOrNull;

      return message == null
          ? const FailureResult<String>(_incompleteResponse)
          : Success<String>(message);
    } catch (error, stackTrace) {
      return FailureResult<String>(failureFromRequest(error, stackTrace));
    }
  }
}

/// A successful envelope without the message the page shows. It should not
/// happen; saying so plainly beats an empty notice if it ever does.
const Failure _incompleteResponse = Failure(
  kind: FailureKind.unknown,
  errors: <String>['The API returned an incomplete response.'],
);

WaitingListEntry _entryFrom(api.WaitingListEntryOutput output) =>
    WaitingListEntry(
      id: output.id ?? '',
      email: output.email ?? '',
      joinedAt:
          output.joinedAt ??
          (throw const FormatException('Waiting-list entry without joinedAt')),
      confirmedAt: output.confirmedAt,
      invitedAt: output.invitedAt,
    );
