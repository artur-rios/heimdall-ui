import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/app_version.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/about/domain/about_repository.dart';
import 'package:heimdall_ui/features/about/presentation/about_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockAboutRepository extends Mock implements AboutRepository {}

void main() {
  late _MockAboutRepository repository;
  late List<Uri> opened;
  late List<LaunchMode> modes;

  setUp(() {
    repository = _MockAboutRepository();
    opened = <Uri>[];
    modes = <LaunchMode>[];
  });

  void apiAnswers() =>
      when(() => repository.apiVersion())
          .thenAnswer((_) async => const Success<String>('6.0.0'));

  void apiFails() => when(() => repository.apiVersion()).thenAnswer(
    (_) async => const FailureResult<String>(
      Failure(kind: FailureKind.network, errors: <String>[]),
    ),
  );

  Future<bool> openLink(
    Uri uri, {
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    opened.add(uri);
    modes.add(mode);

    return true;
  }

  Future<void> pump(
    WidgetTester tester, {
    Size size = compactWindow,
    ThemeData? theme,
    bool signedIn = false,
  }) async {
    await pumpApp(
      tester,
      size: size,
      theme: theme,
      token: signedIn
          ? testToken(testJwt(sub: 'id', email: 'a@b.c', role: 3))
          : null,
      overrides: [aboutRepositoryProvider.overrideWithValue(repository)],
      routerFor: (_) => GoRouter(
        initialLocation: '/about',
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (c, s) => const Text('home')),
          GoRoute(path: '/login', builder: (c, s) => const Text('login')),
          GoRoute(
            path: '/about',
            builder: (c, s) => AboutScreen(openLink: openLink),
          ),
        ],
      ),
    );
  }

  testWidgets('GivenTheApiAnswers_WhenOpened_ThenBothVersionsShow', (
    tester,
  ) async {
    // Given
    apiAnswers();

    // When
    await pump(tester);

    // Then
    expect(find.text(appVersionLabel), findsOneWidget);
    expect(find.text('API version 6.0.0'), findsOneWidget);
  });

  testWidgets('GivenTheApiFails_WhenOpened_ThenTheRestStillShows', (
    tester,
  ) async {
    // Given
    apiFails();

    // When
    await pump(tester);

    // Then
    expect(find.text('API version unavailable'), findsOneWidget);
    expect(find.text(appVersionLabel), findsOneWidget);
    expect(find.text('Author: Artur Rios'), findsOneWidget);
    expect(find.text('Support the project'), findsOneWidget);
    expect(find.text('Documentation'), findsOneWidget);
  });

  testWidgets('GivenEachLink_WhenTapped_ThenItsUrlOpens', (tester) async {
    // Given
    apiAnswers();
    await pump(tester);

    // When
    for (final label in <String>[
      'Author: Artur Rios',
      'Support the project',
      'Documentation',
    ]) {
      await tester.tap(find.text(label));
      await tester.pump();
    }

    // Then
    expect(opened, <Uri>[
      Uri.parse('https://www.artur-rios.tech'),
      Uri.parse('https://www.artur-rios.tech/support'),
      Uri.parse('https://docs.artur-rios.tech/heimdall-docs/docs/'),
    ]);
    expect(modes.toSet(), <LaunchMode>{LaunchMode.externalApplication});
  });

  testWidgets('GivenSignedOut_WhenAboutIsOpened_ThenItShowsWithoutTheShell', (
    tester,
  ) async {
    // Given
    apiAnswers();

    // When
    await pump(tester, size: expandedWindow);

    // Then
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('API version 6.0.0'), findsOneWidget);

    // When
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('login'), findsOneWidget);
  });

  for (final size in <Size>[compactWindow, mediumWindow, expandedWindow]) {
    testWidgets(
      'GivenSignedIn_WhenAboutIsOpened_ThenItShowsInTheShell: $size',
      (tester) async {
        // Given
        apiAnswers();

        // When
        await pump(tester, size: size, signedIn: true);

        // Then
        expect(
          find.byType(size == compactWindow ? NavigationBar : NavigationRail),
          findsOneWidget,
        );
        expect(find.text('API version 6.0.0'), findsOneWidget);
        expect(find.text('Documentation'), findsOneWidget);
      },
    );
  }

  for (final size in <Size>[mediumWindow, expandedWindow]) {
    testWidgets(
      'GivenSignedIn_WhenAboutIsOpened_ThenItsContentStartsUnderTheTitle: $size',
      (tester) async {
        // Given
        apiAnswers();

        // When
        await pump(tester, size: size, signedIn: true);

        // Then
        final title = find.descendant(
          of: find.byType(AppBar),
          matching: find.text('About'),
        );
        // The sidebar's brand is a "Heimdall" too: the page's own is read.
        final heading = find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.text('Heimdall'),
        );
        expect(tester.getTopLeft(heading).dx, tester.getTopLeft(title).dx);
      },
    );
  }

  testWidgets('GivenTheDarkTheme_WhenAboutIsOpened_ThenItShows', (
    tester,
  ) async {
    // Given
    apiAnswers();

    // When
    await pump(tester, theme: buildDarkTheme());

    // Then
    expect(find.text('Support the project'), findsOneWidget);
  });
}
