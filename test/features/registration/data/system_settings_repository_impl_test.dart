import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_api_client/api.dart' show SystemClient;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/registration/data/system_settings_repository_impl.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';

import '../../../support/stub_adapter.dart';

void main() {
  late Dio dio;
  late StubAdapter adapter;

  ApiSystemSettingsRepository repositoryAnswering(StubAnswer answer) {
    adapter = StubAdapter(answer);
    dio.httpClientAdapter = adapter;

    return ApiSystemSettingsRepository(SystemClient(dio));
  }

  StubAnswer mode(String value) => StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{
        'mode': value,
        'updatedAt': '2026-12-01T09:00:00Z',
      },
    },
  );

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  });

  test('GivenInviteOnly_WhenTheModeIsRead_ThenItIsMapped', () async {
    // Given
    final repository = repositoryAnswering(mode('InviteOnly'));

    // When
    final result = await repository.registrationMode();

    // Then
    expect(adapter.methods.single, 'GET');
    expect(adapter.paths.single, '/api/system/registration-mode');
    expect(result.valueOrNull, RegistrationMode.inviteOnly);
  });

  test('GivenAMode_WhenSet_ThenItIsPutAndTheAnswerReturned', () async {
    // Given
    final repository = repositoryAnswering(mode('Closed'));

    // When
    final result = await repository.setRegistrationMode(
      RegistrationMode.closed,
    );

    // Then
    expect(adapter.methods.single, 'PUT');
    expect(adapter.paths.single, '/api/system/registration-mode');
    expect(adapter.requests.single, <String, dynamic>{'mode': 'Closed'});
    expect(result.valueOrNull, RegistrationMode.closed);
  });

  test('GivenInviteOnly_WhenSet_ThenItsWireValueIsSent', () async {
    // Given
    final repository = repositoryAnswering(mode('InviteOnly'));

    // When
    await repository.setRegistrationMode(RegistrationMode.inviteOnly);

    // Then
    expect(adapter.requests.single, <String, dynamic>{'mode': 'InviteOnly'});
  });

  test(
    'GivenAnUnknownMode_WhenRead_ThenAnUnexpectedResponseIsReturned',
    () async {
      // Given
      final repository = repositoryAnswering(mode('Lottery'));

      // When
      final result = await repository.registrationMode();

      // Then
      expect(result.isSuccess, isFalse);
      expect(result.failureOrNull!.errors, <String>[
        kUnexpectedResponseMessage,
      ]);
    },
  );

  test('GivenARefusedMode_WhenSet_ThenTheApiErrorsAreReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 400,
        body: <String, dynamic>{
          'success': false,
          'errors': <String>[
            "Heimdall's registration can only be Closed or InviteOnly.",
          ],
        },
      ),
    );

    // When
    final result = await repository.setRegistrationMode(
      RegistrationMode.openWithInvites,
    );

    // Then
    expect(result.failureOrNull!.kind, FailureKind.validation);
    expect(result.failureOrNull!.errors, <String>[
      "Heimdall's registration can only be Closed or InviteOnly.",
    ]);
  });

  test('GivenNotAnAdmin_WhenRead_ThenForbiddenIsReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 403,
        body: <String, dynamic>{'success': false, 'errors': <String>[]},
      ),
    );

    // When
    final result = await repository.registrationMode();

    // Then
    expect(result.failureOrNull!.kind, FailureKind.forbidden);
  });

  test(
    'GivenAnAnswerWithoutData_WhenRead_ThenAnIncompleteResponseIsReturned',
    () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{'success': true, 'errors': <String>[]},
        ),
      );

      // When
      final result = await repository.registrationMode();

      // Then
      expect(result.isSuccess, isFalse);
      expect(result.failureOrNull!.kind, FailureKind.unknown);
    },
  );
}
