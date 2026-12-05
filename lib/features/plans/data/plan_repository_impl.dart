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
  monthly: _price(output.monthlyPrice),
  yearly: _price(output.yearlyPrice),
);

Price? _price(api.PriceOutput? output) {
  final amount = output?.amount;
  final currency = output?.currencyCode;

  return amount == null || currency == null
      ? null
      : Price(amount: amount, currencyCode: currency);
}
