import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_api_client/api.dart' show AboutClient;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/about/data/about_repository_impl.dart';

import '../../../support/stub_adapter.dart';

void main() {
  late Dio dio;
  late StubAdapter adapter;

  ApiAboutRepository repositoryAnswering(StubAnswer answer) {
    adapter = StubAdapter(answer);
    dio.httpClientAdapter = adapter;

    return ApiAboutRepository(AboutClient(dio));
  }

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  });

  test('GivenARunningApi_WhenItsVersionIsAsked_ThenItIsReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{'version': '6.0.0'},
      ),
    );

    // When
    final result = await repository.apiVersion();

    // Then
    expect(adapter.methods.single, 'GET');
    expect(adapter.paths.single, '/api/about');
    expect(result.valueOrNull, '6.0.0');
  });

  test(
    'GivenAnAnswerWithoutAVersion_WhenAsked_ThenAnIncompleteResponseIsReturned',
    () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(status: 200, body: <String, dynamic>{}),
      );

      // When
      final result = await repository.apiVersion();

      // Then
      expect(result.isSuccess, isFalse);
      expect(result.failureOrNull!.kind, FailureKind.unknown);
    },
  );

  test(
    'GivenAnAnswerOfTheWrongShape_WhenAsked_ThenAnUnexpectedResponseIsReturned',
    () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{'version': '6.0.0', 'commit': 'abc'},
        ),
      );

      // When
      final result = await repository.apiVersion();

      // Then
      expect(result.failureOrNull!.errors, <String>[
        kUnexpectedResponseMessage,
      ]);
    },
  );

  test('GivenNoConnection_WhenAsked_ThenANetworkFailureIsReturned', () async {
    // Given
    final repository = repositoryAnswering(const StubAnswer(status: 0));

    // When
    final result = await repository.apiVersion();

    // Then
    expect(result.failureOrNull!.kind, FailureKind.network);
  });
}
