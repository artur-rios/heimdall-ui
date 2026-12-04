import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/billing_screen.dart';
import 'package:heimdall_ui/shared/formatting/date_time_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

final _growth = CustomerAccount(
  id: 'a1',
  personId: 'p1',
  name: 'Ada Lovelace',
  email: 'ada@example.com',
  status: CustomerAccountStatus.active,
  plan: 'growth',
  planName: 'Growth',
  maxScopes: 5,
  maxUsers: 10000,
  scopes: 2,
  users: 1400,
  complimentary: false,
  createdAt: DateTime.utc(2026, 12, 1),
);

final _noPlan = CustomerAccount(
  id: 'a1',
  personId: 'p1',
  name: 'Ada Lovelace',
  email: 'ada@example.com',
  status: CustomerAccountStatus.noPlan,
  scopes: 0,
  users: 0,
  complimentary: false,
  createdAt: DateTime.utc(2026, 12, 1),
);

void main() {
  late _MockCustomerAccountRepository repository;

  Future<void> pump(
    WidgetTester tester, {
    Size size = expandedWindow,
    double? textScale,
  }) async {
    final router = GoRouter(
      initialLocation: '/billing',
      routes: <RouteBase>[
        GoRoute(
          path: '/billing',
          builder: (context, state) => const BillingScreen(),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      size: size,
      textScale: textScale,
      store: InMemoryTokenStore(),
      token: testToken(
        testJwt(role: 2, extra: <String, Object?>{'customerAccount': 'true'}),
      ),
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(repository),
      ],
    );
  }

  void answerMineWith(Result<CustomerAccount> result) {
    when(() => repository.mine()).thenAnswer((_) async => result);
  }

  setUp(() {
    repository = _MockCustomerAccountRepository();
  });

  testWidgets('GivenAnActiveGrowthAccount_WhenShown_ThenPlanAndUsage', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_growth));

    // When
    await pump(tester);

    // Then
    expect(find.text('Growth'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('2 of 5 scopes'), findsOneWidget);
    expect(find.text('1,400 of 10,000 users'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    expect(find.textContaining('Free'), findsNothing);
  });

  testWidgets('GivenAFreePlanWithAnEnd_WhenShown_ThenItSaysUntilWhen', (
    tester,
  ) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.active,
          plan: 'growth',
          planName: 'Growth',
          maxScopes: 5,
          maxUsers: 10000,
          scopes: 2,
          users: 1400,
          complimentary: true,
          complimentaryUntil: DateTime.utc(2027, 1, 31, 12),
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    final context = tester.element(find.byType(BillingScreen));
    final date = formatDate(context, DateTime.utc(2027, 1, 31, 12));
    expect(find.text('Free until $date'), findsOneWidget);
  });

  testWidgets('GivenAFreePlanWithNoEnd_WhenShown_ThenItSaysFree', (
    tester,
  ) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.active,
          plan: 'scale',
          planName: 'Scale',
          maxScopes: 20,
          maxUsers: 50000,
          scopes: 0,
          users: 0,
          complimentary: true,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Free'), findsOneWidget);
  });

  testWidgets('GivenANoPlanAccount_WhenShown_ThenItSaysThereIsNoPlan', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_noPlan));

    // When
    await pump(tester);

    // Then
    expect(find.text('No plan'), findsOneWidget);
    expect(
      find.text(
        "Your account has no active plan. You can't create scopes or add "
        'users until it has one.',
      ),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('GivenAFailure_WhenShown_ThenItSaysSoAndRetries', (tester) async {
    // Given
    answerMineWith(
      const FailureResult<CustomerAccount>(
        Failure(
          kind: FailureKind.notFound,
          errors: <String>["You don't have a customer account."],
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text("You don't have a customer account."), findsOneWidget);
    verify(() => repository.mine()).called(1);
  });

  for (final (name, size) in <(String, Size)>[
    ('Compact', compactWindow),
    ('Medium', mediumWindow),
    ('Expanded', expandedWindow),
  ]) {
    testWidgets(
      'GivenThreeWindowSizesAndLargeText_WhenShown_ThenNothingOverflows: $name',
      (tester) async {
        // Given
        answerMineWith(Success<CustomerAccount>(_growth));

        // When
        await pump(tester, size: size, textScale: 2);

        // Then
        expect(find.text('Growth'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
