import 'package:heimdall_api_client/api.dart' as api;

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../domain/customer_account.dart';
import '../domain/customer_account_repository.dart';

/// [CustomerAccountRepository] over the generated client. The deletion impact
/// is the persons API's and the move the scopes API's, so it takes all three.
class ApiCustomerAccountRepository implements CustomerAccountRepository {
  const ApiCustomerAccountRepository({
    required this._accounts,
    required this._persons,
    required this._scopes,
  });

  final api.CustomerAccountClient _accounts;
  final api.PersonClient _persons;
  final api.ScopeClient _scopes;

  @override
  Future<Result<CustomerAccount>> mine() => _guard(() async {
    final response = await _accounts.customerAccountGetMine();
    return _account(response.success, response.errors, response.data);
  });

  @override
  Future<Result<Page<CustomerAccount>>> list({
    required int page,
    required int pageSize,
    CustomerAccountStatus? status,
  }) => _guard(() async {
    final response = await _accounts.customerAccountList(
      status: status?.wire,
      pageNumber: page,
      pageSize: pageSize,
    );

    if (response.success != true) {
      return FailureResult<Page<CustomerAccount>>(_refusal(response.errors));
    }

    final items = (response.data ?? const <api.CustomerAccountOutput>[])
        .map(_fromOutput)
        .toList(growable: false);

    return Success<Page<CustomerAccount>>(
      Page<CustomerAccount>(
        items: items,
        pageNumber: response.pageNumber ?? page,
        pageSize: response.pageSize ?? pageSize,
        totalItems: response.totalItems ?? items.length,
        totalPages: response.totalPages ?? 1,
      ),
    );
  });

  @override
  Future<Result<CustomerAccount>> open({
    required String personId,
    String? plan,
    DateTime? until,
  }) => _guard(() async {
    final response = await _accounts.customerAccountOpen(
      body: api.OpenCustomerAccountCommand(
        personId: personId,
        plan: plan,
        until: until,
      ),
    );
    return _account(
      response.success,
      response.errors,
      response.data == null ? null : _commandToOutput(response.data!),
    );
  });

  @override
  Future<Result<CustomerAccount>> grant(
    String accountId, {
    required String plan,
    DateTime? until,
  }) => _guard(() async {
    final response = await _accounts.customerAccountGrantComplimentary(
      accountId: accountId,
      body: api.GrantComplimentaryPlanCommand(plan: plan, until: until),
    );
    return _account(
      response.success,
      response.errors,
      response.data == null ? null : _commandToOutput(response.data!),
    );
  });

  @override
  Future<Result<CustomerAccount>> endGrant(String accountId) =>
      _guard(() async {
        final response = await _accounts.customerAccountEndComplimentary(
          accountId: accountId,
        );
        return _account(
          response.success,
          response.errors,
          response.data == null ? null : _commandToOutput(response.data!),
        );
      });

  @override
  Future<Result<CustomerAccount>> forgetPendingCheckout(String accountId) =>
      _guard(() async {
        final response = await _accounts.customerAccountForgetPendingCheckout(
          accountId: accountId,
        );
        return _account(
          response.success,
          response.errors,
          response.data == null ? null : _commandToOutput(response.data!),
        );
      });

  @override
  Future<Result<DeletionImpact>> deletionImpact({
    String? personId,
    bool permanent = false,
  }) => _guard(() async {
    final response = personId == null
        ? await _persons.personGetMyDeletionImpact()
        : await _persons.personGetDeletionImpact(
            id: personId,
            permanent: permanent ? true : null,
          );

    if (response.success != true) {
      return FailureResult<DeletionImpact>(_refusal(response.errors));
    }

    final data = response.data;

    if (data == null) {
      return const FailureResult<DeletionImpact>(_incompleteResponse);
    }

    return Success<DeletionImpact>(
      DeletionImpact(
        deleted: _impacts(data.deleted),
        frozen: _impacts(data.frozen),
        blocking: _impacts(data.blocking),
      ),
    );
  });

  @override
  Future<Result<void>> moveScope(String scopeId, String accountId) =>
      _guard(() async {
        final response = await _scopes.scopeMoveToCustomerAccount(
          scopeId: scopeId,
          body: api.MoveScopeToCustomerAccountCommand(accountId: accountId),
        );

        return response.success == true
            ? const Success<void>(null)
            : FailureResult<void>(_refusal(response.errors));
      });

  @override
  Future<Result<Uri>> checkout(String plan, String cycle) => _guard(() async {
    final response = await _accounts.customerAccountStartCheckout(
      body: api.StartCheckoutCommand(plan: plan, cycle: cycle),
    );

    return _address(
      response.success,
      response.errors,
      response.data?.checkoutUrl,
    );
  });

  @override
  Future<Result<String?>> changePlan(String plan, String cycle) =>
      _guard(() async {
        final response = await _accounts.customerAccountChangePlan(
          body: api.ChangePlanCommand(plan: plan, cycle: cycle),
        );

        return response.success == true
            ? Success<String?>(response.messages?.firstOrNull)
            : FailureResult<String?>(_refusal(response.errors));
      });

  @override
  Future<Result<Uri>> portal() => _guard(() async {
    final response = await _accounts.customerAccountOpenBillingPortal();

    return _address(response.success, response.errors, response.data?.url);
  });

  /// Runs [send], turning a refused or failed request into a failure that
  /// keeps the API's errors and the status's kind.
  Future<Result<T>> _guard<T>(Future<Result<T>> Function() send) async {
    try {
      return await send();
    } catch (error, stackTrace) {
      return FailureResult<T>(failureFromRequest(error, stackTrace));
    }
  }
}

Failure _refusal(List<String>? errors) =>
    Failure(kind: FailureKind.validation, errors: errors ?? const <String>[]);

Result<CustomerAccount> _account(
  bool? success,
  List<String>? errors,
  api.CustomerAccountOutput? data,
) {
  if (success != true) {
    return FailureResult<CustomerAccount>(_refusal(errors));
  }

  return data == null
      ? const FailureResult<CustomerAccount>(_incompleteResponse)
      : Success<CustomerAccount>(_fromOutput(data));
}

Result<Uri> _address(bool? success, List<String>? errors, String? address) {
  if (success != true) {
    return FailureResult<Uri>(_refusal(errors));
  }

  final uri = address == null ? null : Uri.tryParse(address);

  return uri == null || !uri.hasScheme
      ? const FailureResult<Uri>(_incompleteResponse)
      : Success<Uri>(uri);
}

/// The commands answer the same fields as the query; one mapping reads both.
api.CustomerAccountOutput _commandToOutput(
  api.CustomerAccountCommandOutput output,
) => api.CustomerAccountOutput(
  id: output.id,
  personId: output.personId,
  name: output.name,
  email: output.email,
  status: output.status,
  plan: output.plan,
  planName: output.planName,
  maxScopes: output.maxScopes,
  maxUsers: output.maxUsers,
  scopes: output.scopes,
  users: output.users,
  complimentary: output.complimentary,
  complimentaryUntil: output.complimentaryUntil,
  createdAt: output.createdAt,
);

CustomerAccount _fromOutput(api.CustomerAccountOutput output) =>
    CustomerAccount(
      id: output.id ?? '',
      personId: output.personId,
      name: output.name,
      email: output.email,
      status:
          CustomerAccountStatus.fromWire(output.status) ??
          (throw FormatException(
            'Unknown customer account status',
            output.status,
          )),
      plan: output.plan,
      planName: output.planName,
      maxScopes: output.maxScopes,
      maxUsers: output.maxUsers,
      scopes: output.scopes ?? 0,
      users: output.users ?? 0,
      complimentary: output.complimentary ?? false,
      complimentaryUntil: output.complimentaryUntil,
      billingCycle: output.billingCycle,
      currentPeriodEndsAt: output.currentPeriodEndsAt,
      graceEndsAt: output.graceEndsAt,
      suspendedAt: output.suspendedAt,
      deletionDueAt: output.deletionDueAt,
      lapseCause: LapseCause.fromWire(output.lapseCause),
      subscribed: output.subscribed ?? false,
      cancelsAtPeriodEnd: output.cancelsAtPeriodEnd ?? false,
      pendingCheckout: output.pendingCheckout ?? false,
      pendingCheckoutAt: output.pendingCheckoutAt,
      createdAt:
          output.createdAt ??
          (throw const FormatException('Customer account without createdAt')),
    );

List<ScopeImpact> _impacts(List<api.ScopeImpactOutput>? outputs) =>
    (outputs ?? const <api.ScopeImpactOutput>[])
        .map(
          (output) => ScopeImpact(
            id: output.id ?? '',
            name: output.name ?? '',
            users: output.users ?? 0,
            applications: output.applications ?? 0,
            otherOwners: output.otherOwners ?? const <String>[],
          ),
        )
        .toList(growable: false);

/// A successful envelope without the data the screen shows. It should not
/// happen; saying so plainly beats an empty screen if it ever does.
const Failure _incompleteResponse = Failure(
  kind: FailureKind.unknown,
  errors: <String>['The API returned an incomplete response.'],
);
