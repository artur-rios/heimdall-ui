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
          'monthlyPrices': <Map<String, dynamic>>[
            <String, dynamic>{'amount': 24900, 'currencyCode': 'BRL'},
            <String, dynamic>{'amount': 4900, 'currencyCode': 'USD'},
          ],
          'yearlyPrices': <Map<String, dynamic>>[
            <String, dynamic>{'amount': 49000, 'currencyCode': 'USD'},
          ],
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
    expect(
      plan.monthly.map((price) => (price.amount, price.currencyCode)),
      <(int, String)>[(24900, 'BRL'), (4900, 'USD')],
    );
    expect(
      plan.yearly.map((price) => (price.amount, price.currencyCode)),
      <(int, String)>[(49000, 'USD')],
    );
  });

  test('GivenNoPrices_WhenListed_ThenThePricesAreEmpty', () async {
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
    expect(plan.monthly, isEmpty);
    expect(plan.yearly, isEmpty);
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
