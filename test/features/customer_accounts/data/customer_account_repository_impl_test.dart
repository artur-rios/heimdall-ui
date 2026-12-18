import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_api_client/api.dart'
    show CustomerAccountClient, PersonClient, ScopeClient;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/customer_accounts/data/customer_account_repository_impl.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';

import '../../../support/stub_adapter.dart';

void main() {
  late Dio dio;
  late StubAdapter adapter;

  ApiCustomerAccountRepository repositoryAnswering(StubAnswer answer) {
    adapter = StubAdapter(answer);
    dio.httpClientAdapter = adapter;

    return ApiCustomerAccountRepository(
      accounts: CustomerAccountClient(dio),
      persons: PersonClient(dio),
      scopes: ScopeClient(dio),
    );
  }

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  });

  const account = <String, dynamic>{
    'id': 'a1',
    'personId': 'p1',
    'name': 'Ada Lovelace',
    'email': 'ada@example.com',
    'status': 'active',
    'plan': 'growth',
    'planName': 'Growth',
    'maxScopes': 5,
    'maxUsers': 10000,
    'scopes': 2,
    'users': 140,
    'complimentary': true,
    'complimentaryUntil': '2027-01-31T00:00:00Z',
    'createdAt': '2026-12-01T09:00:00Z',
  };

  StubAnswer answered(int status, Object data, {String? message}) => StubAnswer(
    status: status,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'messages': <String>[?message],
      'data': data,
    },
  );

  StubAnswer refused(int status, String error) => StubAnswer(
    status: status,
    body: <String, dynamic>{
      'success': false,
      'errors': <String>[error],
      'messages': <String>[],
    },
  );

  const unreachable = StubAnswer(status: 0);

  group('mine', () {
    test('GivenAHolder_WhenRead_ThenEveryFieldIsMapped', () async {
      // Given
      final repository = repositoryAnswering(answered(200, account));

      // When
      final result = await repository.mine();

      // Then
      expect(adapter.methods.single, 'GET');
      expect(adapter.paths.single, '/api/customer-account');
      final mine = result.valueOrNull!;
      expect(mine.id, 'a1');
      expect(mine.personId, 'p1');
      expect(mine.name, 'Ada Lovelace');
      expect(mine.email, 'ada@example.com');
      expect(mine.status, CustomerAccountStatus.active);
      expect(mine.plan, 'growth');
      expect(mine.planName, 'Growth');
      expect(mine.maxScopes, 5);
      expect(mine.maxUsers, 10000);
      expect(mine.scopes, 2);
      expect(mine.users, 140);
      expect(mine.complimentary, isTrue);
      expect(mine.complimentaryUntil, DateTime.utc(2027, 1, 31));
      expect(mine.createdAt, DateTime.utc(2026, 12, 1, 9));
    });

    test(
      'GivenAnAccountWithNoPlan_WhenRead_ThenThePlanFieldsAreNull',
      () async {
        // Given
        final repository = repositoryAnswering(
          answered(200, <String, dynamic>{
            ...account,
            'status': 'noPlan',
            'plan': null,
            'planName': null,
            'maxScopes': null,
            'maxUsers': null,
            'complimentary': false,
            'complimentaryUntil': null,
          }),
        );

        // When
        final result = await repository.mine();

        // Then
        final mine = result.valueOrNull!;
        expect(mine.status, CustomerAccountStatus.noPlan);
        expect(mine.plan, isNull);
        expect(mine.maxScopes, isNull);
        expect(mine.complimentary, isFalse);
      },
    );

    test('GivenNoAccount_WhenRead_ThenANotFoundFailure', () async {
      // Given
      final repository = repositoryAnswering(
        refused(404, "You don't have a customer account."),
      );

      // When
      final result = await repository.mine();

      // Then
      expect(result.failureOrNull!.kind, FailureKind.notFound);
      expect(result.failureOrNull!.errors, <String>[
        "You don't have a customer account.",
      ]);
    });

    test('GivenNoNetwork_WhenRead_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.mine();

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('list', () {
    StubAnswer listed(List<Map<String, dynamic>> items) => StubAnswer(
      status: 200,
      body: <String, dynamic>{
        'success': true,
        'errors': <String>[],
        'data': items,
        'pageNumber': 2,
        'pageSize': 20,
        'totalItems': 21,
        'totalPages': 2,
      },
    );

    test('GivenAStatus_WhenListed_ThenItTravelsAndThePageIsMapped', () async {
      // Given
      final repository = repositoryAnswering(
        listed(<Map<String, dynamic>>[account]),
      );

      // When
      final result = await repository.list(
        status: CustomerAccountStatus.active,
        page: 2,
        pageSize: 20,
      );

      // Then
      expect(adapter.methods.single, 'GET');
      expect(adapter.paths.single, '/api/customer-accounts');
      expect(adapter.queries.single, <String, dynamic>{
        'Status': 'active',
        'PageNumber': 2,
        'PageSize': 20,
      });
      final page = result.valueOrNull!;
      expect(page.totalItems, 21);
      expect(page.totalPages, 2);
      expect(page.items.single.id, 'a1');
    });

    test('GivenNoStatus_WhenListed_ThenNoStatusTravels', () async {
      // Given
      final repository = repositoryAnswering(listed(<Map<String, dynamic>>[]));

      // When
      await repository.list(page: 1, pageSize: 20);

      // Then
      expect(adapter.queries.single.containsKey('Status'), isFalse);
    });

    test('GivenANonAdmin_WhenListed_ThenAForbiddenFailure', () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(status: 403, body: <String, dynamic>{}),
      );

      // When
      final result = await repository.list(page: 1, pageSize: 20);

      // Then
      expect(result.failureOrNull!.kind, FailureKind.forbidden);
    });

    test('GivenNoNetwork_WhenListed_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.list(page: 1, pageSize: 20);

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('open', () {
    test(
      'GivenAPersonAndAPlan_WhenOpened_ThenTheyArePostedAndTheAccountAnswers',
      () async {
        // Given
        final repository = repositoryAnswering(answered(201, account));

        // When
        final result = await repository.open(
          personId: 'p1',
          plan: 'growth',
          until: DateTime.utc(2027, 1, 31),
        );

        // Then
        expect(adapter.methods.single, 'POST');
        expect(adapter.paths.single, '/api/customer-accounts');
        expect(adapter.requests.single, <String, dynamic>{
          'personId': 'p1',
          'plan': 'growth',
          'until': '2027-01-31T00:00:00.000Z',
        });
        expect(result.valueOrNull!.id, 'a1');
      },
    );

    test('GivenNoPlan_WhenOpened_ThenOnlyThePersonTravels', () async {
      // Given
      final repository = repositoryAnswering(answered(201, account));

      // When
      await repository.open(personId: 'p1');

      // Then
      expect(adapter.requests.single, <String, dynamic>{'personId': 'p1'});
    });

    test(
      'GivenAnAccountHolder_WhenOpened_ThenAConflictWithItsMessage',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(409, 'This person already has a customer account.'),
        );

        // When
        final result = await repository.open(personId: 'p1');

        // Then
        expect(result.failureOrNull!.kind, FailureKind.conflict);
        expect(result.failureOrNull!.errors, <String>[
          'This person already has a customer account.',
        ]);
      },
    );

    test('GivenAPastEnd_WhenOpened_ThenAValidationFailure', () async {
      // Given
      final repository = repositoryAnswering(
        refused(400, 'The end date must be in the future.'),
      );

      // When
      final result = await repository.open(
        personId: 'p1',
        plan: 'starter',
        until: DateTime.utc(2020),
      );

      // Then
      expect(result.failureOrNull!.kind, FailureKind.validation);
    });

    test('GivenNoNetwork_WhenOpened_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.open(personId: 'p1');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('pending checkout', () {
    test(
      'GivenAPendingCheckout_WhenListed_ThenWhetherAndSinceWhenAreMapped',
      () async {
        // Given
        final other = <String, dynamic>{...account}
          ..['id'] = 'a2'
          ..['pendingCheckout'] = false
          ..['pendingCheckoutAt'] = null;
        final repository = repositoryAnswering(
          StubAnswer(
            status: 200,
            body: <String, dynamic>{
              'success': true,
              'errors': <String>[],
              'messages': <String>[],
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  ...account,
                  'pendingCheckout': true,
                  'pendingCheckoutAt': '2026-12-17T09:30:00Z',
                },
                other,
              ],
              'pageNumber': 1,
              'pageSize': 20,
              'totalItems': 2,
              'totalPages': 1,
            },
          ),
        );

        // When
        final result = await repository.list(page: 1, pageSize: 20);

        // Then
        final items = result.valueOrNull!.items;
        expect(items[0].pendingCheckout, isTrue);
        expect(items[0].pendingCheckoutAt, DateTime.utc(2026, 12, 17, 9, 30));
        expect(items[1].pendingCheckout, isFalse);
        expect(items[1].pendingCheckoutAt, isNull);
      },
    );

    test('GivenAnApiWithoutTheField_WhenRead_ThenNoPendingCheckout', () async {
      // Given
      final repository = repositoryAnswering(answered(200, account));

      // When
      final result = await repository.mine();

      // Then
      expect(result.valueOrNull!.pendingCheckout, isFalse);
      expect(result.valueOrNull!.pendingCheckoutAt, isNull);
    });

    test(
      'GivenAPendingCheckout_WhenForgotten_ThenItIsDeletedFromTheAccount',
      () async {
        // Given
        final repository = repositoryAnswering(
          answered(
            200,
            account,
            message:
                'The pending checkout was forgotten. The customer can check '
                'out again.',
          ),
        );

        // When
        final result = await repository.forgetPendingCheckout('a1');

        // Then
        expect(adapter.methods.single, 'DELETE');
        expect(
          adapter.paths.single,
          '/api/customer-accounts/a1/pending-checkout',
        );
        expect(result.valueOrNull!.id, 'a1');
      },
    );

    test(
      'GivenAnOpenCheckout_WhenForgotten_ThenAConflictWithTheApiMessage',
      () async {
        // Given
        const message =
            'The checkout is still open. The customer can check out again, '
            'which cancels it.';
        final repository = repositoryAnswering(refused(409, message));

        // When
        final result = await repository.forgetPendingCheckout('a1');

        // Then
        expect(result.failureOrNull!.kind, FailureKind.conflict);
        expect(result.failureOrNull!.errors, <String>[message]);
      },
    );

    test(
      'GivenMonetaUnavailable_WhenForgotten_ThenAnUnavailableFailure',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(503, "Billing isn't available right now. Try again later."),
        );

        // When
        final result = await repository.forgetPendingCheckout('a1');

        // Then
        expect(result.failureOrNull!.errors, <String>[
          "Billing isn't available right now. Try again later.",
        ]);
      },
    );
  });

  group('grant and endGrant', () {
    test('GivenAPlan_WhenGranted_ThenItIsPutOnTheAccount', () async {
      // Given
      final repository = repositoryAnswering(answered(200, account));

      // When
      final result = await repository.grant('a1', plan: 'scale');

      // Then
      expect(adapter.methods.single, 'PUT');
      expect(adapter.paths.single, '/api/customer-accounts/a1/complimentary');
      expect(adapter.requests.single, <String, dynamic>{'plan': 'scale'});
      expect(result.valueOrNull!.plan, 'growth');
    });

    test('GivenAnUnknownPlan_WhenGranted_ThenAValidationFailure', () async {
      // Given
      final repository = repositoryAnswering(
        refused(400, 'Choose a plan: starter, growth or scale.'),
      );

      // When
      final result = await repository.grant('a1', plan: 'gold');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.validation);
      expect(result.failureOrNull!.errors, <String>[
        'Choose a plan: starter, growth or scale.',
      ]);
    });

    test('GivenAGrant_WhenEnded_ThenItIsDeletedFromTheAccount', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, <String, dynamic>{...account, 'status': 'noPlan'}),
      );

      // When
      final result = await repository.endGrant('a1');

      // Then
      expect(adapter.methods.single, 'DELETE');
      expect(adapter.paths.single, '/api/customer-accounts/a1/complimentary');
      expect(result.valueOrNull!.status, CustomerAccountStatus.noPlan);
    });

    test('GivenNoGrant_WhenEnded_ThenAConflictFailure', () async {
      // Given
      final repository = repositoryAnswering(
        refused(409, 'This account has no free plan to end.'),
      );

      // When
      final result = await repository.endGrant('a1');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.conflict);
    });

    test('GivenNoNetwork_WhenGranted_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.grant('a1', plan: 'scale');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('deletionImpact', () {
    const impact = <String, dynamic>{
      'deleted': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 's1',
          'name': 'Shop',
          'users': 120,
          'applications': 2,
          'otherOwners': <String>[],
        },
      ],
      'frozen': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 's2',
          'name': 'Blog',
          'users': 8,
          'applications': 1,
          'otherOwners': <String>['Grace Hopper'],
        },
      ],
      'blocking': <Map<String, dynamic>>[],
    };

    test('GivenNoPerson_WhenRead_ThenTheCallersImpactIsMapped', () async {
      // Given
      final repository = repositoryAnswering(answered(200, impact));

      // When
      final result = await repository.deletionImpact();

      // Then
      expect(adapter.methods.single, 'GET');
      expect(adapter.paths.single, '/api/persons/me/deletion-impact');
      final read = result.valueOrNull!;
      expect(read.deleted.single.id, 's1');
      expect(read.deleted.single.name, 'Shop');
      expect(read.deleted.single.users, 120);
      expect(read.deleted.single.applications, 2);
      expect(read.frozen.single.otherOwners, <String>['Grace Hopper']);
      expect(read.blocking, isEmpty);
      expect(read.isEmpty, isFalse);
    });

    test('GivenAPerson_WhenRead_ThenTheirImpactIsAskedFor', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, <String, dynamic>{
          'deleted': <Object>[],
          'frozen': <Object>[],
          'blocking': <Object>[],
        }),
      );

      // When
      final result = await repository.deletionImpact(personId: 'p1');

      // Then
      expect(adapter.paths.single, '/api/persons/p1/deletion-impact');
      expect(result.valueOrNull!.isEmpty, isTrue);
    });

    // UC-10: a hard deletion also purges the logically deleted billed scopes
    // the person alone owns, with every member.
    test('GivenAPermanentDeletion_WhenRead_ThenItsImpactIsAskedFor', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, <String, dynamic>{
          'deleted': <Object>[],
          'frozen': <Object>[],
          'blocking': <Object>[],
        }),
      );

      // When
      await repository.deletionImpact(personId: 'p1', permanent: true);

      // Then
      expect(adapter.paths.single, '/api/persons/p1/deletion-impact');
      expect(adapter.queries.single['permanent'], true);
    });

    test('GivenAnUnknownPerson_WhenRead_ThenANotFoundFailure', () async {
      // Given
      final repository = repositoryAnswering(refused(404, 'Person not found.'));

      // When
      final result = await repository.deletionImpact(personId: 'p1');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.notFound);
    });

    test('GivenNoNetwork_WhenRead_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.deletionImpact();

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('moveScope', () {
    test('GivenAnAccount_WhenAScopeIsMoved_ThenItIsPutOnTheScope', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, <String, dynamic>{
          'id': 's2',
          'name': 'Blog',
          'customerAccountId': 'a2',
        }),
      );

      // When
      final result = await repository.moveScope('s2', 'a2');

      // Then
      expect(adapter.methods.single, 'PUT');
      expect(adapter.paths.single, '/api/scopes/s2/customer-account');
      expect(adapter.requests.single, <String, dynamic>{'accountId': 'a2'});
      expect(result.isSuccess, isTrue);
    });

    test(
      'GivenAHolderWhoIsNoOwner_WhenMoved_ThenAConflictWithItsMessage',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(409, "The account's holder must own this scope."),
        );

        // When
        final result = await repository.moveScope('s2', 'a2');

        // Then
        expect(result.failureOrNull!.kind, FailureKind.conflict);
        expect(result.failureOrNull!.errors, <String>[
          "The account's holder must own this scope.",
        ]);
      },
    );

    test('GivenNoNetwork_WhenMoved_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.moveScope('s2', 'a2');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('CustomerAccountStatus', () {
    test('GivenEachStatus_WhenWritten_ThenItIsTheApisName', () {
      expect(
        CustomerAccountStatus.values.map((status) => status.wire),
        <String>['noPlan', 'active', 'pastDue', 'suspended'],
      );
    });
  });

  group('billing', () {
    test(
      'GivenAnAccountOnTheFreePlan_WhenCheckoutIsStarted_ThenTheUrlIsReturned',
      () async {
        // Given
        final repository = repositoryAnswering(
          answered(200, <String, dynamic>{
            'id': 'txn_1',
            'checkoutUrl': 'https://example.invalid/checkout?_ptxn=txn_1',
          }),
        );

        // When
        final result = await repository.checkout('growth', 'yearly');

        // Then
        expect(adapter.methods.single, 'POST');
        expect(adapter.paths.single, '/api/customer-account/checkout');
        expect(adapter.requests.single, <String, dynamic>{
          'plan': 'growth',
          'cycle': 'yearly',
        });
        expect(
          result.valueOrNull,
          Uri.parse('https://example.invalid/checkout?_ptxn=txn_1'),
        );
      },
    );

    test(
      'GivenASubscription_WhenCheckoutIsStarted_ThenTheConflictIsKept',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(409, 'The account already has a subscription.'),
        );

        // When
        final result = await repository.checkout('growth', 'monthly');

        // Then
        final failure = result.failureOrNull!;
        expect(failure.kind, FailureKind.conflict);
        expect(failure.errors, ['The account already has a subscription.']);
      },
    );

    test(
      'GivenBillingIsOff_WhenCheckoutIsStarted_ThenTheMessageIsKept',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(503, 'Billing is not available.'),
        );

        // When
        final result = await repository.checkout('growth', 'monthly');

        // Then
        final failure = result.failureOrNull!;
        expect(failure.kind, FailureKind.server);
        expect(failure.errors, ['Billing is not available.']);
      },
    );

    test('GivenNoUrl_WhenCheckoutIsStarted_ThenItIsAFailure', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, <String, dynamic>{'id': 'txn_1'}),
      );

      // When
      final result = await repository.checkout('growth', 'monthly');

      // Then
      expect(result.failureOrNull, isNotNull);
    });

    test('GivenASubscription_WhenThePlanChanges_ThenItIsAccepted', () async {
      // Given
      final repository = repositoryAnswering(
        answered(202, account, message: 'Your plan change was sent.'),
      );

      // When
      final result = await repository.changePlan('scale', 'monthly');

      // Then
      expect(adapter.methods.single, 'PUT');
      expect(adapter.paths.single, '/api/customer-account/plan');
      expect(adapter.requests.single, <String, dynamic>{
        'plan': 'scale',
        'cycle': 'monthly',
      });
      expect(result.valueOrNull, 'Your plan change was sent.');
    });

    test(
      'GivenASuspendedAccount_WhenThePlanChanges_ThenTheConflictIsKept',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(
            409,
            'Your account is suspended: pay the open bill in Manage payment '
            'before changing your plan.',
          ),
        );

        // When
        final result = await repository.changePlan('growth', 'monthly');

        // Then
        final failure = result.failureOrNull!;
        expect(failure.kind, FailureKind.conflict);
        expect(failure.errors, [
          'Your account is suspended: pay the open bill in Manage payment '
              'before changing your plan.',
        ]);
      },
    );

    test(
      'GivenTheProviderFails_WhenThePlanChanges_ThenTheMessageIsKept',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(503, 'The payment provider is not available.'),
        );

        // When
        final result = await repository.changePlan('growth', 'monthly');

        // Then
        final failure = result.failureOrNull!;
        expect(failure.kind, FailureKind.server);
        expect(failure.errors, ['The payment provider is not available.']);
      },
    );

    test(
      'GivenAPayingAccount_WhenThePortalIsOpened_ThenTheUrlIsReturned',
      () async {
        // Given
        final repository = repositoryAnswering(
          answered(200, <String, dynamic>{
            'id': 'bps_1',
            'url': 'https://example.invalid/portal',
          }),
        );

        // When
        final result = await repository.portal();

        // Then
        expect(adapter.methods.single, 'POST');
        expect(adapter.paths.single, '/api/customer-account/portal');
        expect(result.valueOrNull, Uri.parse('https://example.invalid/portal'));
      },
    );

    test(
      'GivenAnAccountThatNeverPaid_WhenThePortalIsOpened_ThenItConflicts',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(409, 'The account has never paid.'),
        );

        // When
        final result = await repository.portal();

        // Then
        expect(result.failureOrNull!.kind, FailureKind.conflict);
        expect(result.failureOrNull!.errors, ['The account has never paid.']);
      },
    );

    test(
      'GivenBillingIsOff_WhenThePortalIsOpened_ThenTheMessageIsKept',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(503, 'Billing is not available.'),
        );

        // When
        final result = await repository.portal();

        // Then
        expect(result.failureOrNull!.kind, FailureKind.server);
        expect(result.failureOrNull!.errors, ['Billing is not available.']);
      },
    );

    test('GivenASubscription_WhenRead_ThenTheBillingFieldsAreMapped', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, <String, dynamic>{
          ...account,
          'billingCycle': 'yearly',
          'currentPeriodEndsAt': '2027-12-01T00:00:00Z',
          'graceEndsAt': '2026-12-20T00:00:00Z',
          'subscribed': true,
        }),
      );

      // When
      final mine = (await repository.mine()).valueOrNull!;

      // Then
      expect(mine.billingCycle, 'yearly');
      expect(mine.currentPeriodEndsAt, DateTime.utc(2027, 12, 1));
      expect(mine.graceEndsAt, DateTime.utc(2026, 12, 20));
      expect(mine.subscribed, isTrue);
    });

    test(
      'GivenNoBillingFields_WhenRead_ThenTheAccountIsNotSubscribed',
      () async {
        // Given
        final repository = repositoryAnswering(answered(200, account));

        // When
        final mine = (await repository.mine()).valueOrNull!;

        // Then
        expect(mine.billingCycle, isNull);
        expect(mine.currentPeriodEndsAt, isNull);
        expect(mine.graceEndsAt, isNull);
        expect(mine.subscribed, isFalse);
      },
    );

    test(
      'GivenASuspendedAccount_WhenRead_ThenTheDatesAndCauseAreRead',
      () async {
        // Given
        final repository = repositoryAnswering(
          answered(200, <String, dynamic>{
            ...account,
            'status': 'suspended',
            'suspendedAt': '2026-12-01T00:00:00Z',
            'deletionDueAt': '2027-03-01T00:00:00Z',
            'lapseCause': 'subscriptionEnded',
          }),
        );

        // When
        final mine = (await repository.mine()).valueOrNull!;

        // Then
        expect(mine.status, CustomerAccountStatus.suspended);
        expect(mine.suspendedAt, DateTime.utc(2026, 12, 1));
        expect(mine.deletionDueAt, DateTime.utc(2027, 3, 1));
        expect(mine.lapseCause, LapseCause.subscriptionEnded);
      },
    );

    test('GivenNoLapse_WhenRead_ThenTheLapseFieldsAreNull', () async {
      // Given
      final repository = repositoryAnswering(answered(200, account));

      // When
      final mine = (await repository.mine()).valueOrNull!;

      // Then
      expect(mine.suspendedAt, isNull);
      expect(mine.deletionDueAt, isNull);
      expect(mine.lapseCause, isNull);
    });

    test('GivenAnUnknownLapseCause_WhenRead_ThenItIsNull', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, <String, dynamic>{...account, 'lapseCause': 'other'}),
      );

      // When
      final mine = (await repository.mine()).valueOrNull!;

      // Then
      expect(mine.lapseCause, isNull);
    });

    test('GivenLimitsAndUsage_WhenAsked_ThenTheLimitFlagsFollow', () {
      // Given
      CustomerAccount of(
        int users,
        int scopes, {
        int? maxUsers,
        int? maxScopes,
      }) => CustomerAccount(
        id: 'a',
        status: CustomerAccountStatus.active,
        scopes: scopes,
        users: users,
        complimentary: false,
        createdAt: DateTime.utc(2026),
        maxUsers: maxUsers,
        maxScopes: maxScopes,
      );

      // Then
      expect(of(5, 3, maxUsers: 5, maxScopes: 3).atUserLimit, isTrue);
      expect(of(4, 3, maxUsers: 5, maxScopes: 3).atUserLimit, isFalse);
      expect(of(9, 9).atUserLimit, isFalse);
      expect(of(1, 4, maxUsers: 5, maxScopes: 3).overScopeLimit, isTrue);
      expect(of(1, 3, maxUsers: 5, maxScopes: 3).overScopeLimit, isFalse);
      expect(of(1, 9).overScopeLimit, isFalse);
    });
  });
}
