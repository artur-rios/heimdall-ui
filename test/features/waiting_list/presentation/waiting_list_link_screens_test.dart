import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_repository.dart';
import 'package:heimdall_ui/features/waiting_list/presentation/waiting_list_confirm_screen.dart';
import 'package:heimdall_ui/features/waiting_list/presentation/waiting_list_leave_screen.dart';
import 'package:heimdall_ui/shared/navigation/public_home.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../../../support/pump_app.dart';

class _MockWaitingListRepository extends Mock
    implements WaitingListRepository {}

void main() {
  const confirmed = 'Your place on the waiting list is confirmed.';
  const left = "You've left the waiting list.";
  const invalid = "This link isn't valid.";

  late _MockWaitingListRepository repository;
  late List<(Uri, LaunchMode, String?)> opened;

  setUp(() {
    repository = _MockWaitingListRepository();
    opened = <(Uri, LaunchMode, String?)>[];
  });

  Future<void> pump(
    WidgetTester tester,
    String location, {
    bool installedApp = false,
  }) => pumpApp(
    tester,
    overrides: [
      waitingListRepositoryProvider.overrideWithValue(repository),
      publicHomeProvider.overrideWithValue(
        installedApp ? null : Uri.parse('https://heimdall.example/'),
      ),
      pageOpenerProvider.overrideWithValue((
        url, {
        mode = LaunchMode.platformDefault,
        webOnlyWindowName,
      }) async {
        opened.add((url, mode, webOnlyWindowName));

        return true;
      }),
    ],
    routerFor: (_) => GoRouter(
      initialLocation: location,
      routes: <RouteBase>[
        GoRoute(
          path: '/waiting-list/confirm',
          builder: (c, s) =>
              WaitingListConfirmScreen(token: s.uri.queryParameters['token']),
        ),
        GoRoute(
          path: '/waiting-list/leave',
          builder: (c, s) =>
              WaitingListLeaveScreen(token: s.uri.queryParameters['token']),
        ),
      ],
    ),
  );

  const refusedInvalid = FailureResult<String>(
    Failure(kind: FailureKind.validation, errors: <String>[invalid]),
  );

  group('confirm', () {
    testWidgets('GivenAToken_WhenOpened_ThenNothingIsSentUntilThePress', (
      tester,
    ) async {
      // When — a mail scanner that renders the page stops here, so a stranger
      // typing someone's address can't have it confirmed for them
      await pump(tester, '/waiting-list/confirm?token=t0k3n');
      await tester.pumpAndSettle();

      // Then
      verifyNever(() => repository.confirm(any()));
      expect(
        find.byKey(WaitingListConfirmScreen.confirmButtonKey),
        findsOneWidget,
      );
    });

    testWidgets('GivenAToken_WhenThePressIsMade_ThenItConfirmsAndSaysSo', (
      tester,
    ) async {
      // Given
      when(() => repository.confirm('t0k3n'))
          .thenAnswer((_) async => const Success<String>(confirmed));
      await pump(tester, '/waiting-list/confirm?token=t0k3n');
      await tester.pumpAndSettle();

      // When
      await tester.tap(find.byKey(WaitingListConfirmScreen.confirmButtonKey));
      await tester.pumpAndSettle();

      // Then
      expect(find.text(confirmed), findsOneWidget);
      verify(() => repository.confirm('t0k3n')).called(1);
    });

    testWidgets('GivenNoToken_WhenOpened_ThenInvalidWithoutCalling', (
      tester,
    ) async {
      // When
      await pump(tester, '/waiting-list/confirm');
      await tester.pumpAndSettle();

      // Then
      expect(find.text(invalid), findsOneWidget);
      verifyNever(() => repository.confirm(any()));
    });

    testWidgets(
      'GivenARefusal_WhenPressed_ThenTheServersMessageAndALinkToTheHomePage',
      (tester) async {
        // Given
        when(() => repository.confirm(any()))
            .thenAnswer((_) async => refusedInvalid);
        await pump(tester, '/waiting-list/confirm?token=spent');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(WaitingListConfirmScreen.confirmButtonKey));
        await tester.pumpAndSettle();

        // When
        await tester.tap(find.byKey(WaitingListConfirmScreen.homeLinkKey));
        await tester.pumpAndSettle();

        // Then — the public home page, in place of the app
        expect(opened, <(Uri, LaunchMode, String?)>[
          (
            Uri.parse('https://heimdall.example/'),
            LaunchMode.platformDefault,
            '_self',
          ),
        ]);
      },
    );

    testWidgets('GivenARefusal_WhenPressed_ThenTheServersMessageShows', (
      tester,
    ) async {
      // Given
      when(() => repository.confirm(any()))
          .thenAnswer((_) async => refusedInvalid);
      await pump(tester, '/waiting-list/confirm?token=spent');
      await tester.pumpAndSettle();

      // When
      await tester.tap(find.byKey(WaitingListConfirmScreen.confirmButtonKey));
      await tester.pumpAndSettle();

      // Then
      expect(find.text(invalid), findsOneWidget);
      expect(find.byKey(WaitingListConfirmScreen.homeLinkKey), findsOneWidget);
    });
  });

  testWidgets('GivenAnInstalledApp_WhenRefused_ThenThereIsNoHomePageLink', (
    tester,
  ) async {
    // Given — no site beside it
    when(() => repository.confirm(any()))
        .thenAnswer((_) async => refusedInvalid);
    await pump(tester, '/waiting-list/confirm?token=spent', installedApp: true);
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.byKey(WaitingListConfirmScreen.confirmButtonKey));
    await tester.pumpAndSettle();

    // Then
    expect(find.text(invalid), findsOneWidget);
    expect(find.byKey(WaitingListConfirmScreen.homeLinkKey), findsNothing);
  });

  group('leave', () {
    testWidgets('GivenAToken_WhenOpened_ThenNothingIsSentUntilThePress', (
      tester,
    ) async {
      // When — an email scanner that follows the link stops here
      await pump(tester, '/waiting-list/leave?token=t0k3n');
      await tester.pumpAndSettle();

      // Then
      verifyNever(() => repository.leave(any()));
      expect(find.byKey(WaitingListLeaveScreen.leaveButtonKey), findsOneWidget);
    });

    testWidgets('GivenAToken_WhenThePressIsMade_ThenItLeavesAndSaysSo', (
      tester,
    ) async {
      // Given
      when(() => repository.leave('t0k3n'))
          .thenAnswer((_) async => const Success<String>(left));
      await pump(tester, '/waiting-list/leave?token=t0k3n');
      await tester.pumpAndSettle();

      // When
      await tester.tap(find.byKey(WaitingListLeaveScreen.leaveButtonKey));
      await tester.pumpAndSettle();

      // Then
      verify(() => repository.leave('t0k3n')).called(1);
      expect(find.text(left), findsOneWidget);
      expect(find.byKey(WaitingListLeaveScreen.leaveButtonKey), findsNothing);
    });

    testWidgets('GivenASendInFlight_WhenShown_ThenTheButtonIsDisabled', (
      tester,
    ) async {
      // Given
      final answer = Completer<Result<String>>();
      when(() => repository.leave(any())).thenAnswer((_) => answer.future);
      await pump(tester, '/waiting-list/leave?token=t0k3n');
      await tester.pumpAndSettle();

      // When
      await tester.tap(find.byKey(WaitingListLeaveScreen.leaveButtonKey));
      await tester.pump();

      // Then
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(WaitingListLeaveScreen.leaveButtonKey),
            )
            .onPressed,
        isNull,
      );
      answer.complete(const Success<String>(left));
      await tester.pumpAndSettle();
    });

    testWidgets('GivenAnInvalidLinkAnswer_WhenPressed_ThenItShowsAsIs', (
      tester,
    ) async {
      // Given — left already, or purged: the page says no more than the API
      when(() => repository.leave(any()))
          .thenAnswer((_) async => refusedInvalid);
      await pump(tester, '/waiting-list/leave?token=gone');
      await tester.pumpAndSettle();

      // When
      await tester.tap(find.byKey(WaitingListLeaveScreen.leaveButtonKey));
      await tester.pumpAndSettle();

      // Then
      expect(find.text(invalid), findsOneWidget);
    });

    testWidgets('GivenNoToken_WhenOpened_ThenInvalidAndNoButton', (
      tester,
    ) async {
      // When
      await pump(tester, '/waiting-list/leave');
      await tester.pumpAndSettle();

      // Then
      expect(find.text(invalid), findsOneWidget);
      expect(find.byKey(WaitingListLeaveScreen.leaveButtonKey), findsNothing);
    });
  });
}
