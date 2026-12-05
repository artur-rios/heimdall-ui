import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_api_client/api.dart' show PlanClient;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/plans/data/plan_repository_impl.dart';

import '../../../support/stub_adapter.dart';

void main() {
  late Dio dio;
  late StubAdapter adapter;

  ApiPlanRepository repositoryAnswering(StubAnswer answer) {
    adapter = StubAdapter(answer);
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
      ..httpClientAdapter = adapter;

    return ApiPlanRepository(PlanClient(dio));
  }

  StubAnswer answered(List<Map<String, dynamic>> data) => StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'messages': <String>[],
      'data': data,
    },
  );

  test('GivenPricedPlans_WhenListed_ThenLimitsAndPricesAreMapped', () async {
    // Given
    final repository = repositoryAnswering(
      answered(<Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'growth',
          'name': 'Growth',
          'maxScopes': 5,
          'maxUsers': 10000,
          'monthlyPrice': <String, dynamic>{
            'amount': 4900,
            'currencyCode': 'USD',
          },
          'yearlyPrice': <String, dynamic>{
            'amount': 49000,
            'currencyCode': 'USD',
          },
        },
      ]),
    );

    // When
    final result = await repository.list();

    // Then
    expect(adapter.methods.single, 'GET');
    expect(adapter.paths.single, '/api/plans');
    final plan = result.valueOrNull!.single;
    expect(plan.code, 'growth');
    expect(plan.name, 'Growth');
    expect(plan.maxScopes, 5);
    expect(plan.maxUsers, 10000);
    expect(plan.monthly!.amount, 4900);
    expect(plan.monthly!.currencyCode, 'USD');
    expect(plan.yearly!.amount, 49000);
  });

  test('GivenNullPrices_WhenListed_ThenThePricesAreNull', () async {
    // Given
    final repository = repositoryAnswering(
      answered(<Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'starter',
          'name': 'Starter',
          'maxScopes': 1,
          'maxUsers': 1000,
        },
      ]),
    );

    // When
    final plan = (await repository.list()).valueOrNull!.single;

    // Then
    expect(plan.monthly, isNull);
    expect(plan.yearly, isNull);
  });

  test('GivenTheApiIsDown_WhenListed_ThenItIsAFailure', () async {
    // Given
    final repository = repositoryAnswering(const StubAnswer(status: 503));

    // When
    final result = await repository.list();

    // Then
    expect(result.failureOrNull!.kind, FailureKind.server);
  });
}
