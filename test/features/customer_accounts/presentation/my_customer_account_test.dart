import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/my_customer_account.dart';
import 'package:mocktail/mocktail.dart';

class _MockAccounts extends Mock implements CustomerAccountRepository {}

CustomerAccount _account(String id) => CustomerAccount(
  id: id,
  status: CustomerAccountStatus.active,
  scopes: 0,
  users: 0,
  complimentary: false,
  createdAt: DateTime.utc(2026, 12, 1),
);

void main() {
  late _MockAccounts accounts;
  late ProviderContainer container;

  setUp(() {
    accounts = _MockAccounts();
    when(() => accounts.mine())
        .thenAnswer((_) async => Success<CustomerAccount>(_account('a1')));
    container = ProviderContainer(
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(accounts),
      ],
    );
    addTearDown(container.dispose);
  });

  test('GivenBothProviders_WhenRead_ThenTheAccountIsFetchedOnce', () async {
    // When
    final account = await container.read(myCustomerAccountProvider.future);
    final id = await container.read(myCustomerAccountIdProvider.future);

    // Then
    expect(account?.id, 'a1');
    expect(id, 'a1');
    verify(() => accounts.mine()).called(1);
  });

  test(
    'GivenBothProviders_WhenTheAccountIsInvalidated_ThenOneFetchFeedsBoth',
    () async {
      // Given
      container.listen(myCustomerAccountIdProvider, (_, _) {});
      await container.read(myCustomerAccountIdProvider.future);
      when(() => accounts.mine())
          .thenAnswer((_) async => Success<CustomerAccount>(_account('a2')));

      // When
      container.invalidate(myCustomerAccountProvider);
      final id = await container.read(myCustomerAccountIdProvider.future);

      // Then
      expect(id, 'a2');
      verify(() => accounts.mine()).called(2);
    },
  );

  test('GivenNoAccount_WhenTheIdIsRead_ThenItIsNull', () async {
    // Given
    when(() => accounts.mine()).thenAnswer(
      (_) async => const FailureResult<CustomerAccount>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );

    // When
    final id = await container.read(myCustomerAccountIdProvider.future);

    // Then
    expect(id, isNull);
  });
}
