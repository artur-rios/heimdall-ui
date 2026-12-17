import 'package:heimdall_api_client/api.dart' as api;

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../domain/plan.dart';
import '../domain/plan_repository.dart';

/// [PlanRepository] over the generated client.
class ApiPlanRepository implements PlanRepository {
  const ApiPlanRepository(this._plans);

  final api.PlanClient _plans;

  @override
  Future<Result<List<Plan>>> list() async {
    try {
      final response = await _plans.planList();

      if (response.success != true) {
        return FailureResult<List<Plan>>(
          Failure(
            kind: FailureKind.validation,
            errors: response.errors ?? const <String>[],
          ),
        );
      }

      return Success<List<Plan>>(
        (response.data ?? const <api.PlanOutput>[])
            .map(_plan)
            .toList(growable: false),
      );
    } catch (error, stackTrace) {
      return FailureResult<List<Plan>>(failureFromRequest(error, stackTrace));
    }
  }
}

Plan _plan(api.PlanOutput output) => Plan(
  code: output.code ?? '',
  name: output.name ?? '',
  maxScopes: output.maxScopes ?? 0,
  maxUsers: output.maxUsers ?? 0,
  monthly: _prices(output.monthlyPrices),
  yearly: _prices(output.yearlyPrices),
);

/// The prices the API gives, leaving out any it gives without an amount or a
/// currency.
List<Price> _prices(List<api.PriceOutput>? outputs) => <Price>[
  for (final output in outputs ?? const <api.PriceOutput>[])
    if ((output.amount, output.currencyCode) case (
      final int amount,
      final String currency,
    ))
      Price(amount: amount, currencyCode: currency),
];
