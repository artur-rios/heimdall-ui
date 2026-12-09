import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import 'waiting_list_entry.dart';

/// Heimdall's waiting list: confirmed or left from its email, and read by
/// System Admins (UI-46). It is joined from the static home page (UI-45),
/// whose own script sends the form (`tool/static_pages/waiting-list.js`).
abstract interface class WaitingListRepository {
  /// Confirms the entry the emailed [token] names; answers the server's
  /// message.
  Future<Result<String>> confirm(String token);

  /// Removes the entry the emailed [token] names; answers the server's
  /// message.
  Future<Result<String>> leave(String token);

  /// One page of the list, oldest first: the confirmed entries, or the
  /// unconfirmed ones when [confirmed] is false. With [invited], only the
  /// entries a customer invitation was (true) or wasn't (false) sent to.
  Future<Result<Page<WaitingListEntry>>> list({
    required int page,
    required int pageSize,
    bool confirmed = true,
    bool? invited,
  });

  /// Removes an entry.
  Future<Result<void>> remove(String entryId);
}

final Provider<WaitingListRepository> waitingListRepositoryProvider =
    Provider<WaitingListRepository>(
      (ref) => throw UnimplementedError(
        'waitingListRepositoryProvider must be overridden',
      ),
    );
