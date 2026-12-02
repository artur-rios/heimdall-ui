import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/about/domain/about_repository.dart';
import 'package:heimdall_ui/features/about/presentation/about_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/pump_app.dart';

class _MockAboutRepository extends Mock implements AboutRepository {}

void main() {
  late _MockAboutRepository repository;

  setUp(() => repository = _MockAboutRepository());

  test('GivenTheApiAnswers_WhenRead_ThenItIsTheVersion', () async {
    // Given
    when(() => repository.apiVersion())
        .thenAnswer((_) async => const Success<String>('6.0.0'));
    final container = testContainer(
      overrides: [aboutRepositoryProvider.overrideWithValue(repository)],
    );

    // When
    final version = await container.read(aboutControllerProvider.future);

    // Then
    expect(version, '6.0.0');
  });

  test('GivenTheApiFails_WhenRead_ThenItIsNull', () async {
    // Given
    when(() => repository.apiVersion()).thenAnswer(
      (_) async => const FailureResult<String>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    final container = testContainer(
      overrides: [aboutRepositoryProvider.overrideWithValue(repository)],
    );

    // When
    final version = await container.read(aboutControllerProvider.future);

    // Then
    expect(version, isNull);
  });
}
