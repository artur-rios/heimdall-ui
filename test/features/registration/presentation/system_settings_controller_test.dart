import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/registration/domain/system_settings_repository.dart';
import 'package:heimdall_ui/features/registration/presentation/system_settings_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/late_answer.dart';

class _MockSystemSettingsRepository extends Mock
    implements SystemSettingsRepository {}

const _refused = Failure(
  kind: FailureKind.forbidden,
  errors: <String>['Only a System Admin may change this.'],
);

void main() {
  late _MockSystemSettingsRepository repository;
  late ProviderContainer container;

  SystemSettingsController controllerUnderTest() {
    container = ProviderContainer(
      overrides: <Override>[
        systemSettingsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    return container.read(systemSettingsControllerProvider.notifier);
  }

  SystemSettingsState currentState() =>
      container.read(systemSettingsControllerProvider);

  SystemSettingsLoaded loaded() => currentState() as SystemSettingsLoaded;

  setUpAll(() {
    registerFallbackValue(RegistrationMode.closed);
  });

  setUp(() {
    repository = _MockSystemSettingsRepository();
  });

  test('GivenTheModeIsRead_WhenLoaded_ThenItIsHeld', () async {
    // Given
    when(() => repository.registrationMode())
        .thenAnswer((_) async => const Success(RegistrationMode.inviteOnly));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect(loaded().mode, RegistrationMode.inviteOnly);
  });

  test('GivenTheModeCannotBeRead_WhenLoaded_ThenItIsUnavailable', () async {
    // Given
    when(() => repository.registrationMode())
        .thenAnswer((_) async => const FailureResult(_refused));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect((currentState() as SystemSettingsUnavailable).failure, _refused);
  });

  test('GivenALoadedMode_WhenChanged_ThenTheConfirmedModeIsHeld', () async {
    // Given
    when(() => repository.registrationMode())
        .thenAnswer((_) async => const Success(RegistrationMode.inviteOnly));
    when(() => repository.setRegistrationMode(any()))
        .thenAnswer((_) async => const Success(RegistrationMode.closed));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setRegistrationMode(RegistrationMode.closed);

    // Then
    expect(loaded().mode, RegistrationMode.closed);
    expect(loaded().failure, isNull);
    verify(() => repository.setRegistrationMode(RegistrationMode.closed))
        .called(1);
  });

  test('GivenARefusedChange_WhenChanged_ThenTheConfirmedModeStays', () async {
    // Given
    when(() => repository.registrationMode())
        .thenAnswer((_) async => const Success(RegistrationMode.inviteOnly));
    when(() => repository.setRegistrationMode(any()))
        .thenAnswer((_) async => const FailureResult(_refused));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setRegistrationMode(RegistrationMode.closed);

    // Then
    expect(loaded().mode, RegistrationMode.inviteOnly);
    expect(loaded().failure, _refused);
    expect(loaded().isBusy, isFalse);
  });

  test('GivenAWriteInFlight_WhenChangedAgain_ThenOneRequestIsSent', () async {
    // Given
    final answer = Completer<Result<RegistrationMode>>();
    when(() => repository.registrationMode())
        .thenAnswer((_) async => const Success(RegistrationMode.inviteOnly));
    when(() => repository.setRegistrationMode(any()))
        .thenAnswer((_) => answer.future);
    final controller = controllerUnderTest();
    await controller.load();

    // When
    final first = controller.setRegistrationMode(RegistrationMode.closed);
    await controller.setRegistrationMode(RegistrationMode.closed);
    answer.complete(const Success(RegistrationMode.closed));
    await first;

    // Then
    verify(() => repository.setRegistrationMode(any())).called(1);
  });

  test(
    'GivenALateAnswer_WhenTheSessionEndedMeanwhile_ThenItIsDropped',
    () async {
      // Given
      final answer = Completer<Result<RegistrationMode>>();
      when(() => repository.registrationMode())
          .thenAnswer((_) => answer.future);
      final controller = controllerUnderTest();

      // When
      await answerAfterReset(
        container,
        systemSettingsControllerProvider,
        reset: systemSettingsControllerProvider,
        start: controller.load,
        answer: () => answer.complete(const Success(RegistrationMode.closed)),
      );

      // Then
      expect(currentState(), isA<SystemSettingsLoading>());
    },
  );
}
