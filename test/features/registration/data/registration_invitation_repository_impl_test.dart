import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_api_client/api.dart' show RegistrationInvitationClient;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/registration/data/registration_invitation_repository_impl.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';

import '../../../support/stub_adapter.dart';

void main() {
  late Dio dio;
  late StubAdapter adapter;

  ApiRegistrationInvitationRepository repositoryAnswering(StubAnswer answer) {
    adapter = StubAdapter(answer);
    dio.httpClientAdapter = adapter;

    return ApiRegistrationInvitationRepository(
      RegistrationInvitationClient(dio),
    );
  }

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  });

  StubAnswer sent(List<Map<String, dynamic>> results) => StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{'results': results},
    },
  );

  const invitation = <String, dynamic>{
    'id': 'i1',
    'email': 'ada@example.com',
    'status': 'Used',
    'createdAt': '2026-11-01T09:00:00Z',
    'expiresAt': '2026-11-08T09:00:00Z',
    'usedAt': '2026-11-02T10:00:00Z',
    'revokedAt': null,
    'invitedById': 'p1',
    'invitedByName': 'Grace Hopper',
  };

  StubAnswer listed(List<Map<String, dynamic>> items) => StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': items,
      'pageNumber': 1,
      'pageSize': 20,
      'totalItems': items.length,
      'totalPages': 1,
    },
  );

  const revoked = StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{'id': 'i1'},
    },
  );

  group('InvitationTarget', () {
    test('GivenTwoTargetsOfTheSameScope_WhenCompared_ThenTheyAreEqual', () {
      // Given
      const a = ScopeTarget('s1');
      const b = ScopeTarget('s1');

      // When / Then
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const ScopeTarget('s2')));
      expect(const HeimdallTarget(), const HeimdallTarget());
      expect(const HeimdallTarget().hashCode, const HeimdallTarget().hashCode);
      expect(a, isNot(const HeimdallTarget()));
    });
  });

  group('send', () {
    test(
      'GivenHeimdall_WhenSent_ThenTheSystemEndpointGetsTheAddressesAndLifetime',
      () async {
        // Given
        final repository = repositoryAnswering(sent(<Map<String, dynamic>>[]));

        // When
        await repository.send(
          const HeimdallTarget(),
          emails: <String>['ada@example.com', 'grace@example.com'],
          lifetime: const Duration(days: 7),
        );

        // Then
        expect(adapter.methods.single, 'POST');
        expect(adapter.paths.single, '/api/system/registration-invitations');
        expect(adapter.requests.single, <String, dynamic>{
          'emails': <String>['ada@example.com', 'grace@example.com'],
          'lifetimeInSeconds': 604800,
        });
      },
    );

    test('GivenACustomerKindAndAFreePlan_WhenSent_ThenTheyTravel', () async {
      // Given
      final repository = repositoryAnswering(sent(<Map<String, dynamic>>[]));

      // When
      await repository.send(
        const HeimdallTarget(),
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
        kind: InvitationKind.customer,
        complimentaryPlan: 'growth',
        complimentaryUntil: DateTime.utc(2027, 1, 31),
      );

      // Then
      expect(adapter.requests.single, <String, dynamic>{
        'kind': 'customer',
        'complimentaryPlan': 'growth',
        'complimentaryUntil': '2027-01-31T00:00:00.000Z',
        'emails': <String>['ada@example.com'],
        'lifetimeInSeconds': 604800,
      });
    });

    test('GivenAScope_WhenSent_ThenTheScopesEndpointIsAddressed', () async {
      // Given
      final repository = repositoryAnswering(sent(<Map<String, dynamic>>[]));

      // When
      await repository.send(
        const ScopeTarget('s1'),
        emails: <String>['ada@example.com'],
        lifetime: const Duration(hours: 1),
      );

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/scopes/s1/registration-invitations');
      expect(adapter.requests.single['lifetimeInSeconds'], 3600);
    });

    test('GivenEachOutcome_WhenSent_ThenEveryAddressIsMapped', () async {
      // Given
      final repository = repositoryAnswering(
        sent(<Map<String, dynamic>>[
          <String, dynamic>{
            'email': 'ada@example.com',
            'outcome': 'Sent',
            'invitationId': 'i1',
            'expiresAt': '2026-12-09T09:00:00Z',
          },
          <String, dynamic>{
            'email': 'grace@example.com',
            'outcome': 'AlreadyRegistered',
            'invitationId': null,
            'expiresAt': null,
          },
          <String, dynamic>{
            'email': 'alan@example.com',
            'outcome': 'CoolingDown',
          },
          <String, dynamic>{'email': 'not-an-address', 'outcome': 'Invalid'},
        ]),
      );

      // When
      final result = await repository.send(
        const ScopeTarget('s1'),
        emails: <String>[
          'ada@example.com',
          'grace@example.com',
          'alan@example.com',
          'not-an-address',
        ],
        lifetime: const Duration(days: 7),
      );

      // Then
      final results = result.valueOrNull!;
      expect(results.map((r) => r.email), <String>[
        'ada@example.com',
        'grace@example.com',
        'alan@example.com',
        'not-an-address',
      ]);
      expect(results.map((r) => r.outcome), <InvitationSendOutcome>[
        InvitationSendOutcome.sent,
        InvitationSendOutcome.alreadyRegistered,
        InvitationSendOutcome.coolingDown,
        InvitationSendOutcome.invalid,
      ]);
      expect(results.first.expiresAt, DateTime.utc(2026, 12, 9, 9));
      expect(results[1].expiresAt, isNull);
    });

    test('GivenEachOutcome_WhenLabelled_ThenTheLabelIsTheSpecs', () {
      // Given / When
      final labels = InvitationSendOutcome.values.map((o) => o.label);

      // Then
      expect(labels, <String>[
        'Sent',
        'Already registered',
        'Sent recently — try again in a few minutes',
        'Not a valid address',
      ]);
    });

    test(
      'GivenAnUnknownOutcome_WhenSent_ThenAnUnexpectedResponseIsReturned',
      () async {
        // Given
        final repository = repositoryAnswering(
          sent(<Map<String, dynamic>>[
            <String, dynamic>{'email': 'ada@example.com', 'outcome': 'Bounced'},
          ]),
        );

        // When
        final result = await repository.send(
          const HeimdallTarget(),
          emails: <String>['ada@example.com'],
          lifetime: const Duration(days: 7),
        );

        // Then
        expect(result, isA<FailureResult<List<InvitationSendResult>>>());
        expect(result.failureOrNull!.errors, <String>[
          kUnexpectedResponseMessage,
        ]);
      },
    );

    test(
      'GivenAClosedTarget_WhenSent_ThenTheConflictCarriesTheApiErrors',
      () async {
        // Given
        final repository = repositoryAnswering(
          const StubAnswer(
            status: 409,
            body: <String, dynamic>{
              'success': false,
              'errors': <String>[
                "Registration here doesn't accept invitations.",
              ],
            },
          ),
        );

        // When
        final result = await repository.send(
          const ScopeTarget('s1'),
          emails: <String>['ada@example.com'],
          lifetime: const Duration(days: 7),
        );

        // Then
        expect(result.failureOrNull!.kind, FailureKind.conflict);
        expect(result.failureOrNull!.errors, <String>[
          "Registration here doesn't accept invitations.",
        ]);
      },
    );

    test(
      'GivenARefusalInsideA200_WhenSent_ThenItIsAValidationFailure',
      () async {
        // Given
        final repository = repositoryAnswering(
          const StubAnswer(
            status: 200,
            body: <String, dynamic>{
              'success': false,
              'errors': <String>[
                'At most 50 email addresses can be invited at once.',
              ],
            },
          ),
        );

        // When
        final result = await repository.send(
          const HeimdallTarget(),
          emails: <String>['ada@example.com'],
          lifetime: const Duration(days: 7),
        );

        // Then
        expect(result.failureOrNull!.kind, FailureKind.validation);
        expect(result.failureOrNull!.errors, <String>[
          'At most 50 email addresses can be invited at once.',
        ]);
      },
    );

    test(
      'GivenASuccessWithoutResults_WhenSent_ThenAnIncompleteResponseIsReturned',
      () async {
        // Given
        final repository = repositoryAnswering(
          const StubAnswer(
            status: 200,
            body: <String, dynamic>{
              'success': true,
              'errors': <String>[],
              'data': <String, dynamic>{},
            },
          ),
        );

        // When
        final result = await repository.send(
          const ScopeTarget('s1'),
          emails: <String>['ada@example.com'],
          lifetime: const Duration(days: 7),
        );

        // Then
        expect(result, isA<FailureResult<List<InvitationSendResult>>>());
        expect(result.failureOrNull!.errors, <String>[
          'The API returned an incomplete response.',
        ]);
      },
    );

    test('GivenNoConnection_WhenSent_ThenANetworkFailureIsReturned', () async {
      // Given
      final repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.send(
        const HeimdallTarget(),
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
      );

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('list', () {
    test(
      'GivenHeimdallAndAStatus_WhenListed_ThenTheSystemEndpointGetsTheFilter',
      () async {
        // Given
        final repository = repositoryAnswering(
          listed(<Map<String, dynamic>>[]),
        );

        // When
        await repository.list(
          const HeimdallTarget(),
          status: InvitationStatus.exhausted,
        );

        // Then
        expect(adapter.methods.single, 'GET');
        expect(adapter.paths.single, '/api/system/registration-invitations');
        expect(adapter.queries.single, <String, dynamic>{
          'Status': 'Exhausted',
          'PageNumber': 1,
          'PageSize': 20,
        });
      },
    );

    test(
      'GivenAScopeAndNoStatus_WhenListed_ThenNoStatusIsSentToTheScope',
      () async {
        // Given
        final repository = repositoryAnswering(
          listed(<Map<String, dynamic>>[]),
        );

        // When
        await repository.list(const ScopeTarget('s1'), pageNumber: 3);

        // Then
        expect(adapter.paths.single, '/api/scopes/s1/registration-invitations');
        expect(adapter.queries.single, <String, dynamic>{
          'PageNumber': 3,
          'PageSize': 20,
        });
      },
    );

    test('GivenAPage_WhenListed_ThenEachInvitationIsMapped', () async {
      // Given
      final repository = repositoryAnswering(
        listed(<Map<String, dynamic>>[invitation]),
      );

      // When
      final result = await repository.list(const ScopeTarget('s1'));

      // Then
      final page = result.valueOrNull!;
      expect(page.totalItems, 1);
      final item = page.items.single;
      expect(item.id, 'i1');
      expect(item.email, 'ada@example.com');
      expect(item.status, InvitationStatus.used);
      expect(item.createdAt, DateTime.utc(2026, 11, 1, 9));
      expect(item.expiresAt, DateTime.utc(2026, 11, 8, 9));
      expect(item.usedAt, DateTime.utc(2026, 11, 2, 10));
      expect(item.revokedAt, isNull);
      expect(item.invitedByName, 'Grace Hopper');
    });

    // FR-RI-26 — an application of the scope sent it with its own token.
    test(
      'GivenAnApplicationsInvitation_WhenListed_ThenTheApplicationIsTheSender',
      () async {
        // Given
        final repository = repositoryAnswering(
          listed(<Map<String, dynamic>>[
            <String, dynamic>{
              ...invitation,
              'invitedById': null,
              'invitedByName': null,
              'invitedByApplicationId': 'a1',
              'invitedByApplicationName': 'Moneta',
            },
          ]),
        );

        // When
        final result = await repository.list(const ScopeTarget('s1'));

        // Then
        final item = result.valueOrNull!.items.single;
        expect(item.invitedByName, isNull);
        expect(item.invitedByApplicationName, 'Moneta');
      },
    );

    test(
      'GivenACustomerInvitation_WhenListed_ThenItsKindAndFreePlanAreMapped',
      () async {
        // Given
        final repository = repositoryAnswering(
          listed(<Map<String, dynamic>>[
            <String, dynamic>{
              ...invitation,
              'kind': 'Customer',
              'complimentaryPlan': 'growth',
              'complimentaryUntil': '2027-01-31T00:00:00Z',
            },
          ]),
        );

        // When
        final result = await repository.list(const HeimdallTarget());

        // Then
        final item = result.valueOrNull!.items.single;
        expect(item.kind, InvitationKind.customer);
        expect(item.complimentaryPlan, 'growth');
        expect(item.complimentaryUntil, DateTime.utc(2027, 1, 31));
      },
    );

    test('GivenEachKind_WhenWritten_ThenItIsTheApisNameAndLabelled', () {
      expect(InvitationKind.values.map((kind) => kind.wire), <String>[
        'scopeUser',
        'systemAdmin',
        'customer',
      ]);
      expect(InvitationKind.values.map((kind) => kind.label), <String>[
        'Scope user',
        'System Admin',
        'Customer',
      ]);
    });

    test('GivenEachStatus_WhenLabelled_ThenTheLabelIsItsName', () {
      // Given / When
      final labels = InvitationStatus.values.map((s) => s.label);

      // Then
      expect(labels, <String>[
        'Pending',
        'Used',
        'Revoked',
        'Expired',
        'Exhausted',
      ]);
    });

    test(
      'GivenAnUnknownStatus_WhenListed_ThenAnUnexpectedResponseIsReturned',
      () async {
        // Given
        final repository = repositoryAnswering(
          listed(<Map<String, dynamic>>[
            <String, dynamic>{...invitation, 'status': 'Archived'},
          ]),
        );

        // When
        final result = await repository.list(const HeimdallTarget());

        // Then
        expect(result.isSuccess, isFalse);
        expect(result.failureOrNull!.errors, <String>[
          kUnexpectedResponseMessage,
        ]);
      },
    );

    test('GivenAForbiddenScope_WhenListed_ThenForbiddenIsReturned', () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(
          status: 403,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['You do not own this scope.'],
          },
        ),
      );

      // When
      final result = await repository.list(const ScopeTarget('s1'));

      // Then
      expect(result.failureOrNull!.kind, FailureKind.forbidden);
      expect(result.failureOrNull!.errors, <String>[
        'You do not own this scope.',
      ]);
    });
  });

  group('revoke', () {
    test(
      'GivenHeimdall_WhenRevoked_ThenTheSystemInvitationIsDeleted',
      () async {
        // Given
        final repository = repositoryAnswering(revoked);

        // When
        final result = await repository.revoke(const HeimdallTarget(), 'i1');

        // Then
        expect(result.isSuccess, isTrue);
        expect(adapter.methods.single, 'DELETE');
        expect(adapter.paths.single, '/api/system/registration-invitations/i1');
      },
    );

    test('GivenAScope_WhenRevoked_ThenTheScopesInvitationIsDeleted', () async {
      // Given
      final repository = repositoryAnswering(revoked);

      // When
      await repository.revoke(const ScopeTarget('s1'), 'i1');

      // Then
      expect(adapter.methods.single, 'DELETE');
      expect(
        adapter.paths.single,
        '/api/scopes/s1/registration-invitations/i1',
      );
    });

    test('GivenAnInvitationUsedMeanwhile_WhenRevoked_ThenTheConflictCarriesTheApiErrors', () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(
          status: 409,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['This invitation was already used.'],
          },
        ),
      );

      // When
      final result = await repository.revoke(const ScopeTarget('s1'), 'i1');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.conflict);
      expect(result.failureOrNull!.errors, <String>[
        'This invitation was already used.',
      ]);
    });

    test('GivenAGoneInvitation_WhenRevoked_ThenNotFoundIsReturned', () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(
          status: 404,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['Invitation not found.'],
          },
        ),
      );

      // When
      final result = await repository.revoke(const HeimdallTarget(), 'i1');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.notFound);
    });
  });
}
