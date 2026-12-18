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

/// Why an account lapsed, as the API names it (`null` while it hasn't, and
/// for a lapse recorded before the cause was; that one reads as
/// [paymentFailed] for display).
enum LapseCause {
  paymentFailed('paymentFailed'),
  subscriptionEnded('subscriptionEnded'),
  grantEnded('grantEnded');

  const LapseCause(this.wire);

  /// The name the API reads and writes.
  final String wire;

  /// The cause the API named, or `null` for none or one this client doesn't
  /// know.
  static LapseCause? fromWire(String? wire) {
    for (final cause in values) {
      if (cause.wire == wire) {
        return cause;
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
    this.suspendedAt,
    this.deletionDueAt,
    this.lapseCause,
    this.subscribed = false,
    this.cancelsAtPeriodEnd = false,
    this.pendingCheckout = false,
    this.pendingCheckoutAt,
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

  /// Whether the subscription ends, rather than renews, at
  /// [currentPeriodEndsAt]: the customer canceled it in Moneta's customer area.
  final bool cancelsAtPeriodEnd;

  /// When the account was suspended, when its scopes are deleted if still
  /// unpaid, and why it lapsed (all `null` while it hasn't).
  final DateTime? suspendedAt;
  final DateTime? deletionDueAt;
  final LapseCause? lapseCause;

  /// Whether the account has a subscription with the payment provider.
  final bool subscribed;

  /// Whether the account has a checkout at the payment provider that no
  /// subscription has settled yet, and when it was started (`null` when the
  /// API doesn't know). A System Admin may forget it (UC-84).
  final bool pendingCheckout;
  final DateTime? pendingCheckoutAt;

  final DateTime createdAt;

  /// The cause to tell the customer about. The API stores a cause only once
  /// its billing pass has acted, so a lapse not yet recorded reads as the
  /// free grant ending when the plan was a grant, and as a failed payment
  /// otherwise.
  LapseCause get shownLapseCause =>
      lapseCause ??
      (complimentary ? LapseCause.grantEnded : LapseCause.paymentFailed);

  /// Whether the account has lost its holder.
  bool get holderless => personId == null;

  /// Whether the plan's user limit is reached.
  bool get atUserLimit => maxUsers != null && users >= maxUsers!;

  /// Whether the account has more scopes than the plan allows.
  bool get overScopeLimit => maxScopes != null && scopes > maxScopes!;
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
