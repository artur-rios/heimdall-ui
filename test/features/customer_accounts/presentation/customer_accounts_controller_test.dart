import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/network/envelope.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/customer_accounts_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

final _adaNoPlan = CustomerAccount(
  id: 'a1',
  personId: 'p1',
  name: 'Ada',
  email: 'ada@example.com',
  status: CustomerAccountStatus.noPlan,
  scopes: 0,
  users: 0,
  complimentary: false,
  createdAt: DateTime.utc(2026, 12, 1),
);

final _adaOnGrowth = CustomerAccount(
  id: 'a1',
  personId: 'p1',
  name: 'Ada',
  email: 'ada@example.com',
  status: CustomerAccountStatus.active,
  plan: 'growth',
  planName: 'Growth',
  maxScopes: 5,
  maxUsers: 10000,
  scopes: 0,
  users: 0,
  complimentary: true,
  complimentaryUntil: DateTime.utc(2027, 1, 31),
  createdAt: DateTime.utc(2026, 12, 1),
);

final _adaPending = CustomerAccount(
  id: 'a1',
  personId: 'p1',
  name: 'Ada',
  email: 'ada@example.com',
  status: CustomerAccountStatus.noPlan,
  scopes: 0,
  users: 0,
  complimentary: false,
  pendingCheckout: true,
  pendingCheckoutAt: DateTime.utc(2026, 12, 17, 9, 30),
  createdAt: DateTime.utc(2026, 12, 1),
);

Page<CustomerAccount> _page(List<CustomerAccount> items) =>
    Page<CustomerAccount>(
      items: items,
      pageNumber: 1,
      pageSize: 20,
      totalItems: items.length,
      totalPages: 1,
    );

void main() {
  late _MockCustomerAccountRepository repository;
  late ProviderContainer container;

  setUpAll(() => registerFallbackValue(CustomerAccountStatus.active));

  setUp(() {
    repository = _MockCustomerAccountRepository();
    container = ProviderContainer(
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
  });

  void listAnswers(List<Page<CustomerAccount>> pages) {
    final queue = List<Page<CustomerAccount>>.of(pages);
    when(
      () => repository.list(
        page: any(named: 'page'),
        pageSize: any(named: 'pageSize'),
        status: any(named: 'status'),
      ),
    ).thenAnswer(
      (_) async => Success<Page<CustomerAccount>>(
        queue.length > 1 ? queue.removeAt(0) : queue.single,
      ),
    );
  }

  CustomerAccountsController controller() =>
      container.read(customerAccountsControllerProvider.notifier);

  CustomerAccountsState state() =>
      container.read(customerAccountsControllerProvider);

  test('GivenAStatus_WhenFiltered_ThenOnlyThatStatusIsAsked', () async {
    // Given
    listAnswers(<Page<CustomerAccount>>[_page(<CustomerAccount>[])]);
    await controller().load();

    // When
    await controller().setStatus(CustomerAccountStatus.pastDue);

    // Then
    verify(
      () => repository.list(
        page: 1,
        pageSize: 20,
        status: CustomerAccountStatus.pastDue,
      ),
    ).called(1);
    expect(state().query.status, CustomerAccountStatus.pastDue);
  });

  test(
    'GivenAnAccount_WhenGrantingGrowth_ThenGrantIsCalledAndTheRowRefreshes',
    () async {
      // Given
      listAnswers(<Page<CustomerAccount>>[
        _page(<CustomerAccount>[_adaNoPlan]),
        _page(<CustomerAccount>[_adaOnGrowth]),
      ]);
      when(
        () => repository.grant(
          'a1',
          plan: 'growth',
          until: DateTime.utc(2027, 1, 31),
        ),
      ).thenAnswer((_) async => Success<CustomerAccount>(_adaOnGrowth));
      await controller().load();

      // When
      await controller().grant(
        _adaNoPlan,
        plan: 'growth',
        until: DateTime.utc(2027, 1, 31),
      );

      // Then
      final loaded = state() as CustomerAccountsLoaded;
      expect(loaded.page.items.single.plan, 'growth');
      expect(loaded.notice, 'Ada is on Growth, free.');
      expect(loaded.actionFailure, isNull);
    },
  );

  test('GivenAGrant_WhenEnded_ThenEndGrantIsCalled', () async {
    // Given
    listAnswers(<Page<CustomerAccount>>[
      _page(<CustomerAccount>[_adaOnGrowth]),
      _page(<CustomerAccount>[_adaNoPlan]),
    ]);
    when(() => repository.endGrant('a1'))
        .thenAnswer((_) async => Success<CustomerAccount>(_adaNoPlan));
    await controller().load();

    // When
    await controller().endGrant(_adaOnGrowth);

    // Then
    verify(() => repository.endGrant('a1')).called(1);
    final loaded = state() as CustomerAccountsLoaded;
    expect(loaded.page.items.single.complimentary, isFalse);
    expect(loaded.notice, "Ada's free plan has ended.");
  });

  test('GivenAConflict_WhenOpening_ThenTheFailureIsKept', () async {
    // Given
    const conflict = Failure(
      kind: FailureKind.conflict,
      errors: <String>['This person already has a customer account.'],
    );
    listAnswers(<Page<CustomerAccount>>[
      _page(<CustomerAccount>[_adaNoPlan]),
    ]);
    when(
      () => repository.open(personId: 'p1'),
    ).thenAnswer((_) async => const FailureResult<CustomerAccount>(conflict));
    await controller().load();

    // When
    await controller().open(personId: 'p1', name: 'Ada');

    // Then
    final loaded = state() as CustomerAccountsLoaded;
    expect(loaded.actionFailure, same(conflict));
    expect(loaded.notice, isNull);
    expect(loaded.busy, isFalse);
  });

  test(
    'GivenAPendingCheckout_WhenForgotten_ThenTheRowRefreshesAndTheNoticeSaysSo',
    () async {
      // Given
      listAnswers(<Page<CustomerAccount>>[
        _page(<CustomerAccount>[_adaPending]),
        _page(<CustomerAccount>[_adaNoPlan]),
      ]);
      when(() => repository.forgetPendingCheckout('a1'))
          .thenAnswer((_) async => Success<CustomerAccount>(_adaNoPlan));
      await controller().load();

      // When
      await controller().forgetPendingCheckout(_adaPending);

      // Then
      verify(() => repository.forgetPendingCheckout('a1')).called(1);
      final loaded = state() as CustomerAccountsLoaded;
      expect(loaded.page.items.single.pendingCheckout, isFalse);
      expect(
        loaded.notice,
        "Ada's pending checkout is forgotten: they can check out again.",
      );
      expect(loaded.actionFailure, isNull);
    },
  );

  test('GivenAProcessingCheckout_WhenForgotten_ThenTheRefusalIsKept', () async {
    // Given
    const refusal = Failure(
      kind: FailureKind.conflict,
      errors: <String>[
        "The checkout's payment is being processed. Try again later.",
      ],
    );
    listAnswers(<Page<CustomerAccount>>[
      _page(<CustomerAccount>[_adaPending]),
    ]);
    when(() => repository.forgetPendingCheckout('a1'))
        .thenAnswer((_) async => const FailureResult<CustomerAccount>(refusal));
    await controller().load();

    // When
    await controller().forgetPendingCheckout(_adaPending);

    // Then
    final loaded = state() as CustomerAccountsLoaded;
    expect(loaded.actionFailure, same(refusal));
    expect(loaded.page.items.single.pendingCheckout, isTrue);
    expect(loaded.notice, isNull);
  });
}
