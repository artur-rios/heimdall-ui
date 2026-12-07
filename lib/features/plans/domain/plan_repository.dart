import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import 'plan.dart';

/// The public plans with their limits and prices.
abstract interface class PlanRepository {
  /// The plans, smallest first, as the API lists them.
  Future<Result<List<Plan>>> list();
}

final Provider<PlanRepository> planRepositoryProvider =
    Provider<PlanRepository>(
      (ref) =>
          throw UnimplementedError('planRepositoryProvider must be overridden'),
    );
