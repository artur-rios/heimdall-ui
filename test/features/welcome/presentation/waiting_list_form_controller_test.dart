import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_repository.dart';
import 'package:heimdall_ui/features/welcome/presentation/waiting_list_form_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockWaitingListRepository extends Mock
    implements WaitingListRepository {}

void main() {
  const accepted =
      'Thanks. If the address is new, a confirmation email is on its way.';

  late _MockWaitingListRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _MockWaitingListRepository();
    container = ProviderContainer(
      overrides: [waitingListRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    // The provider goes with its screen; a listener stands in for the screen.
    container.listen(waitingListFormControllerProvider, (_, _) {});
  });

  WaitingListFormController controller() =>
      container.read(waitingListFormControllerProvider.notifier);

  WaitingListFormState state() =>
      container.read(waitingListFormControllerProvider);

  test('GivenTheServerAccepts_WhenJoined_ThenItsMessageShows', () async {
    // Given
    when(() => repository.join('ada@example.com'))
        .thenAnswer((_) async => const Success<String>(accepted));

    // When
    final joined = await controller().join('  ada@example.com ');

    // Then — sent trimmed
    expect(joined, isTrue);
    expect(state().message, accepted);
    expect(state().failure, isNull);
    expect(state().sending, isFalse);
  });

  test('GivenTheServerRefuses_WhenJoined_ThenTheFailureShows', () async {
    // Given
    when(() => repository.join(any())).thenAnswer(
      (_) async => const FailureResult<String>(
        Failure(
          kind: FailureKind.server,
          errors: <String>["The waiting list isn't open."],
        ),
      ),
    );

    // When
    final joined = await controller().join('ada@example.com');

    // Then
    expect(joined, isFalse);
    expect(state().message, isNull);
    expect(state().failure!.displayMessage, "The waiting list isn't open.");
  });

  test('GivenAJoinInFlight_WhenJoinedAgain_ThenNothingMoreIsSent', () async {
    // Given
    final answer = Completer<Result<String>>();
    when(() => repository.join(any())).thenAnswer((_) => answer.future);
    final first = controller().join('ada@example.com');

    // When
    final second = await controller().join('ada@example.com');

    // Then
    expect(state().sending, isTrue);
    expect(second, isFalse);
    answer.complete(const Success<String>(accepted));
    await first;
    verify(() => repository.join(any())).called(1);
  });
}
