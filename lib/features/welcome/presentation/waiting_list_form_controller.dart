import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../../waiting_list/domain/waiting_list_repository.dart';

/// How far UI-45's join has got.
class WaitingListFormState {
  const WaitingListFormState({
    this.sending = false,
    this.message,
    this.failure,
  });

  /// A join is on its way; none other may start.
  final bool sending;

  /// The server's answer to the last join, shown as given: the same for every
  /// valid address, so it says nothing about who is listed.
  final String? message;

  /// Why the last join was refused, or could not be sent.
  final Failure? failure;
}

/// Goes with the page: an answer is for the visit that asked.
final NotifierProvider<WaitingListFormController, WaitingListFormState>
waitingListFormControllerProvider =
    NotifierProvider.autoDispose<
      WaitingListFormController,
      WaitingListFormState
    >(WaitingListFormController.new);

/// UI-45 — sends the public page's waiting-list form.
class WaitingListFormController extends Notifier<WaitingListFormState>
    with BuildEpoch<WaitingListFormState> {
  @override
  WaitingListFormState build() {
    startEpoch();

    return const WaitingListFormState();
  }

  /// Leaves [email], trimmed, on the list. Answers whether the server took
  /// it, so the form clears its field only then. A call while one is in
  /// flight sends nothing.
  Future<bool> join(String email) async {
    if (state.sending) {
      return false;
    }

    state = const WaitingListFormState(sending: true);

    final epoch = this.epoch;
    final result = await ref
        .read(waitingListRepositoryProvider)
        .join(email.trim());

    if (!isCurrent(epoch)) {
      return false;
    }

    state = result.fold(
      onSuccess: (message) => WaitingListFormState(message: message),
      onFailure: (failure) => WaitingListFormState(failure: failure),
    );

    return result.isSuccess;
  }
}
