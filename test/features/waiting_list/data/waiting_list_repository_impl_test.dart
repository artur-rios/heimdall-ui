import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_api_client/api.dart' show WaitingListClient;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/waiting_list/data/waiting_list_repository_impl.dart';

import '../../../support/stub_adapter.dart';

void main() {
  late Dio dio;
  late StubAdapter adapter;

  ApiWaitingListRepository repositoryAnswering(StubAnswer answer) {
    adapter = StubAdapter(answer);
    dio.httpClientAdapter = adapter;

    return ApiWaitingListRepository(WaitingListClient(dio));
  }

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  });

  StubAnswer answered(int status, String message) => StubAnswer(
    status: status,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'messages': <String>[message],
      'data': <String, dynamic>{},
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

  group('join', () {
    test('GivenAnAddress_WhenJoined_ThenItIsPostedAndTheServersMessageAnswers', () async {
      // Given
      final repository = repositoryAnswering(
        answered(
          202,
          'Thanks. If the address is new, a confirmation email is on its way.',
        ),
      );

      // When
      final result = await repository.join('ada@example.com');

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/waiting-list');
      expect(adapter.requests.single, <String, dynamic>{
        'email': 'ada@example.com',
      });
      expect(
        result.valueOrNull,
        'Thanks. If the address is new, a confirmation email is on its way.',
      );
    });

    test('GivenAMalformedAddress_WhenJoined_ThenAValidationFailure', () async {
      // Given
      final repository = repositoryAnswering(
        refused(400, 'Enter a valid email address.'),
      );

      // When
      final result = await repository.join('nope');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.validation);
      expect(result.failureOrNull!.errors, <String>[
        'Enter a valid email address.',
      ]);
    });

    test(
      'GivenAClosedList_WhenJoined_ThenAServerFailureWithItsMessage',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(503, "The waiting list isn't open."),
        );

        // When
        final result = await repository.join('ada@example.com');

        // Then
        expect(result.failureOrNull!.kind, FailureKind.server);
        expect(result.failureOrNull!.errors, <String>[
          "The waiting list isn't open.",
        ]);
      },
    );

    test('GivenNoNetwork_WhenJoined_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.join('ada@example.com');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.network);
    });
  });

  group('confirm and leave', () {
    test(
      'GivenAToken_WhenConfirmed_ThenItIsPostedAndTheMessageAnswers',
      () async {
        // Given
        final repository = repositoryAnswering(
          answered(200, 'Your place on the waiting list is confirmed.'),
        );

        // When
        final result = await repository.confirm('t0k3n');

        // Then
        expect(adapter.paths.single, '/api/waiting-list/confirm');
        expect(adapter.requests.single, <String, dynamic>{'token': 't0k3n'});
        expect(
          result.valueOrNull,
          'Your place on the waiting list is confirmed.',
        );
      },
    );

    test('GivenAToken_WhenLeft_ThenItIsPostedAndTheMessageAnswers', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, "You've left the waiting list."),
      );

      // When
      final result = await repository.leave('t0k3n');

      // Then
      expect(adapter.paths.single, '/api/waiting-list/leave');
      expect(adapter.requests.single, <String, dynamic>{'token': 't0k3n'});
      expect(result.valueOrNull, "You've left the waiting list.");
    });

    test(
      'GivenASpentToken_WhenConfirmedOrLeft_ThenAValidationFailure',
      () async {
        // Given
        final repository = repositoryAnswering(
          refused(400, "This link isn't valid."),
        );

        // When
        final confirmed = await repository.confirm('spent');
        final left = await repository.leave('spent');

        // Then
        for (final result in <Result<String>>[confirmed, left]) {
          expect(result.failureOrNull!.kind, FailureKind.validation);
          expect(result.failureOrNull!.errors, <String>[
            "This link isn't valid.",
          ]);
        }
      },
    );

    test('GivenNoNetwork_WhenConfirmed_ThenANetworkFailure', () async {
      // Given
      final repository = repositoryAnswering(unreachable);

      // When
      final result = await repository.confirm('t0k3n');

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

    test(
      'GivenConfirmedEntries_WhenListed_ThenThePageAndEachEntryAreMapped',
      () async {
        // Given
        final repository = repositoryAnswering(
          listed(<Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'e1',
              'email': 'ada@example.com',
              'joinedAt': '2026-11-01T09:00:00Z',
              'confirmedAt': '2026-11-01T09:05:00Z',
            },
          ]),
        );

        // When
        final result = await repository.list(page: 2, pageSize: 20);

        // Then
        expect(adapter.methods.single, 'GET');
        expect(adapter.paths.single, '/api/waiting-list');
        expect(adapter.queries.single, <String, dynamic>{
          'Confirmed': true,
          'PageNumber': 2,
          'PageSize': 20,
        });
        final page = result.valueOrNull!;
        expect(page.pageNumber, 2);
        expect(page.totalItems, 21);
        expect(page.totalPages, 2);
        final entry = page.items.single;
        expect(entry.id, 'e1');
        expect(entry.email, 'ada@example.com');
        expect(entry.joinedAt, DateTime.utc(2026, 11, 1, 9));
        expect(entry.confirmedAt, DateTime.utc(2026, 11, 1, 9, 5));
      },
    );

    test('GivenUnconfirmed_WhenListed_ThenConfirmedFalseIsSent', () async {
      // Given
      final repository = repositoryAnswering(listed(<Map<String, dynamic>>[]));

      // When
      await repository.list(page: 1, pageSize: 20, confirmed: false);

      // Then
      expect(adapter.queries.single['Confirmed'], false);
    });

    test('GivenUninvited_WhenListed_ThenInvitedFalseIsSent', () async {
      // Given
      final repository = repositoryAnswering(listed(<Map<String, dynamic>>[]));

      // When
      await repository.list(page: 1, pageSize: 20, invited: false);

      // Then
      expect(adapter.queries.single['Invited'], false);
    });

    test('GivenNoInvitedFilter_WhenListed_ThenNoneIsSent', () async {
      // Given
      final repository = repositoryAnswering(listed(<Map<String, dynamic>>[]));

      // When
      await repository.list(page: 1, pageSize: 20);

      // Then
      expect(adapter.queries.single.containsKey('Invited'), isFalse);
    });

    test('GivenAnInvitedEntry_WhenListed_ThenItsInvitedAtIsMapped', () async {
      // Given
      final repository = repositoryAnswering(
        listed(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'e1',
            'email': 'ada@example.com',
            'joinedAt': '2026-11-01T09:00:00Z',
            'confirmedAt': '2026-11-01T09:05:00Z',
            'invitedAt': '2026-12-04T10:00:00Z',
          },
        ]),
      );

      // When
      final result = await repository.list(page: 1, pageSize: 20);

      // Then
      expect(
        result.valueOrNull!.items.single.invitedAt,
        DateTime.utc(2026, 12, 4, 10),
      );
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
  });

  group('remove', () {
    test('GivenAnEntry_WhenRemoved_ThenItsAddressIsDeleted', () async {
      // Given
      final repository = repositoryAnswering(
        answered(200, 'The entry was removed.'),
      );

      // When
      final result = await repository.remove('e1');

      // Then
      expect(adapter.methods.single, 'DELETE');
      expect(adapter.paths.single, '/api/waiting-list/e1');
      expect(result.isSuccess, isTrue);
    });

    test('GivenAGoneEntry_WhenRemoved_ThenANotFoundFailure', () async {
      // Given
      final repository = repositoryAnswering(
        refused(404, 'Waiting-list entry not found.'),
      );

      // When
      final result = await repository.remove('e1');

      // Then
      expect(result.failureOrNull!.kind, FailureKind.notFound);
    });
  });
}
