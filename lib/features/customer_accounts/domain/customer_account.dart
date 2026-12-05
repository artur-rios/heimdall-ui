/// Where a customer account stands (FR-BI-02), as the API names it: the
/// effective status, so a lapsed free plan or a holderless account reads as
/// [noPlan].
enum CustomerAccountStatus {
  noPlan('noPlan', 'No plan'),
  active('active', 'Active'),
  pastDue('pastDue', 'Past due'),
  suspended('suspended', 'Suspended');

  const CustomerAccountStatus(this.wire, this.label);

  /// The name the API reads and writes.
  final String wire;

  final String label;

  /// The status the API named, or `null` for one this client doesn't know.
  static CustomerAccountStatus? fromWire(String? wire) {
    for (final status in values) {
      if (status.wire == wire) {
        return status;
      }
    }

    return null;
  }
}

/// A customer account (UC-75, UC-81): who holds it, its plan, and its usage
/// against the plan's limits.
class CustomerAccount {
  const CustomerAccount({
    required this.id,
    required this.status,
    required this.scopes,
    required this.users,
    required this.complimentary,
    required this.createdAt,
    this.personId,
    this.name,
    this.email,
    this.plan,
    this.planName,
    this.maxScopes,
    this.maxUsers,
    this.complimentaryUntil,
    this.billingCycle,
    this.currentPeriodEndsAt,
    this.graceEndsAt,
    this.subscribed = false,
  });

  final String id;

  /// The holder; all three are `null` for an account whose holder was
  /// deleted while a scope of theirs had another owner (holderless).
  final String? personId;
  final String? name;
  final String? email;

  final CustomerAccountStatus status;

  /// The plan's code and name; `null` while the account has no plan in force.
  final String? plan;
  final String? planName;

  /// The plan's limits; `null` while the account has no plan in force.
  final int? maxScopes;
  final int? maxUsers;

  /// What counts against the limits now (FR-BI-01).
  final int scopes;
  final int users;

  /// Whether the plan is a free grant, and when it ends (`null` for none).
  final bool complimentary;
  final DateTime? complimentaryUntil;

  /// The subscription's cycle, `monthly` or `yearly`; `null` with none.
  final String? billingCycle;

  /// When the paid period ends, and when the grace after a failed payment
  /// ends (`null` when not in grace).
  final DateTime? currentPeriodEndsAt;
  final DateTime? graceEndsAt;

  /// Whether the account has a subscription with the payment provider.
  final bool subscribed;

  final DateTime createdAt;

  /// Whether the account has lost its holder.
  bool get holderless => personId == null;
}

/// One scope a deletion would touch (FR-BI-07).
class ScopeImpact {
  const ScopeImpact({
    required this.id,
    required this.name,
    required this.users,
    required this.applications,
    this.otherOwners = const <String>[],
  });

  final String id;
  final String name;
  final int users;
  final int applications;

  /// The names of the owners who keep a frozen scope.
  final List<String> otherOwners;
}

/// What deleting or erasing a person would take with them (FR-BI-07): the
/// billed scopes deleted with them, those that stay frozen with their other
/// owners, and the unbilled scopes that still refuse the deletion.
class DeletionImpact {
  const DeletionImpact({
    this.deleted = const <ScopeImpact>[],
    this.frozen = const <ScopeImpact>[],
    this.blocking = const <ScopeImpact>[],
  });

  final List<ScopeImpact> deleted;
  final List<ScopeImpact> frozen;
  final List<ScopeImpact> blocking;

  /// Whether the deletion touches no scope at all.
  bool get isEmpty => deleted.isEmpty && frozen.isEmpty && blocking.isEmpty;
}
