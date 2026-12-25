import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/home/presentation/destinations.dart';
import 'package:heimdall_ui/shared/layout/adaptive_scaffold.dart';
import 'package:heimdall_ui/shared/layout/destination.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';
import '../../support/real_metrics.dart';

void main() {
  // The test engine's own face is a full em wide per letter, which no rail
  // label could fit in two lines; the labels are measured in the app's
  // typeface, loaded under an alias so that no later test in the bundle is
  // measured with it.
  setUpAll(loadRealMetrics);

  const destinations = <AppDestination>[
    AppDestination(label: 'Scopes', icon: Icons.domain, route: '/scopes'),
    AppDestination(label: 'Persons', icon: Icons.people, route: '/persons'),
  ];

  Future<void> pumpAt(
    WidgetTester tester,
    Size size, {
    ValueChanged<int>? onDestinationSelected,
    ThemeData? theme,
  }) async {
    useWindow(tester, size);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildLightTheme(),
        home: AdaptiveScaffold(
          destinations: destinations,
          selectedIndex: 0,
          onDestinationSelected: onDestinationSelected ?? (_) {},
          title: const Text('Heimdall'),
          body: const Text('content'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('GivenCompactWidth_WhenRendered_ThenShowsBottomNavigation', (
    tester,
  ) async {
    // Given / When
    await pumpAt(tester, const Size(400, 800));

    // Then
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('content'), findsOneWidget);
  });

  testWidgets('GivenMediumWidth_WhenRendered_ThenShowsCollapsedRail', (
    tester,
  ) async {
    // Given / When
    await pumpAt(tester, const Size(800, 800));

    // Then
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isFalse);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('GivenExpandedWidth_WhenRendered_ThenShowsExtendedRail', (
    tester,
  ) async {
    // Given / When
    await pumpAt(tester, const Size(1400, 900));

    // Then
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isTrue);
  });

  testWidgets(
    'GivenCompactWidth_WhenDestinationTapped_ThenSelectionIsReported',
    (tester) async {
      // Given
      var selected = -1;
      await pumpAt(
        tester,
        const Size(400, 800),
        onDestinationSelected: (index) => selected = index,
      );

      // When
      await tester.tap(find.text('Persons'));
      await tester.pumpAndSettle();

      // Then
      expect(selected, 1);
    },
  );

  testWidgets('GivenDarkTheme_WhenRendered_ThenTheShellStillRenders', (
    tester,
  ) async {
    // Given / When
    await pumpAt(tester, const Size(1400, 900), theme: buildDarkTheme());

    // Then
    expect(find.text('content'), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
  });

  // #144 — a System Admin's five destinations on a short window, or with the
  // soft keyboard open, are more than the rail's height; the rail scrolls
  // rather than overflowing, so the last one stays reachable.
  for (final (:name, :size, :keyboard)
      in <({String name, Size size, double keyboard})>[
        (name: 'AShortWindow', size: const Size(640, 360), keyboard: 0),
        (name: 'TheKeyboardOpen', size: const Size(900, 800), keyboard: 380),
      ]) {
    testWidgets(
      'Given${name}AndSevenDestinations_WhenRendered_ThenTheRailFitsAndTheLastCanBeTapped',
      (tester) async {
        // Given
        final systemAdmin = destinationsFor(
          const Principal(id: 'p', email: '', role: Role.systemAdmin),
        );
        expect(systemAdmin, hasLength(7));
        expect(systemAdmin.last.label, 'About');
        var selected = -1;
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        addTearDown(tester.view.reset);

        // When
        final errors = await _errorsDuring(() async {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildLightTheme(),
              home: AdaptiveScaffold(
                destinations: systemAdmin,
                selectedIndex: 0,
                onDestinationSelected: (index) => selected = index,
                title: const Text('Heimdall'),
                body: const Text('content'),
              ),
            ),
          );
          await tester.pumpAndSettle();
        });

        // Then
        expect(errors, isEmpty);
        final last = find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('About'),
        );
        await tester.ensureVisible(last);
        await tester.pumpAndSettle();
        expect(last.hitTestable(), findsOneWidget);
        await tester.tap(last);
        expect(selected, 6);
      },
    );
  }

  // On iOS and Android the route's PrimaryScrollController is handed to every
  // primary scroll view below it. A scrolling rail must not claim it, or the
  // body's list shares it and a keyboard scroll finds two positions.
  testWidgets(
    'GivenSixDestinationsAndAScrollableBody_WhenPageDownIsPressed_ThenOnlyTheBodyScrolls',
    (tester) async {
      // Given
      final systemAdmin = destinationsFor(
        const Principal(id: 'p', email: '', role: Role.systemAdmin),
      );
      useWindow(tester, const Size(900, 800));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: AdaptiveScaffold(
            destinations: systemAdmin,
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            title: const Text('Heimdall'),
            body: ListView(
              children: <Widget>[
                for (var row = 0; row < 100; row++) Text('Row $row'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The controller the body's list inherits as its primary one.
      final primary = PrimaryScrollController.of(
        tester.element(find.byType(ListView)),
      );

      // When
      final errors = await _errorsDuring(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
      });

      // Then
      expect(errors, isEmpty);
      expect(primary.positions, hasLength(1));
      expect(primary.offset, greaterThan(0));
    },
    // The variant sets the platform and puts it back after each run.
    variant: TargetPlatformVariant.mobile(),
  );

  // The shell is Bifrost's: a phone's bar holds four and a "More" sheet.
  final admin = destinationsFor(
    const Principal(id: 'p', email: '', role: Role.systemAdmin),
  );

  Future<void> pumpWith(
    WidgetTester tester,
    Size size, {
    List<AppDestination>? items,
    int selectedIndex = 0,
    ValueChanged<int>? onSelected,
    Widget? leading,
    List<Widget>? actions,
    Widget? title = const Text('Heimdall'),
    EdgeInsets? padding,
    Widget body = const Text('content'),
  }) async {
    useWindow(tester, size);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(padding: padding ?? MediaQuery.paddingOf(context)),
            child: AdaptiveScaffold(
              destinations: items ?? admin,
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelected ?? (_) {},
              title: title,
              leading: leading,
              actions: actions,
              body: body,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'GivenCompactWidthAndSevenDestinations_WhenRendered_ThenFourAndMoreAreInTheBar',
    (tester) async {
      await pumpWith(tester, const Size(400, 800));

      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(moreLabel),
        ),
        findsOneWidget,
      );
      expect(find.text('About'), findsNothing);
    },
  );

  testWidgets(
    'GivenCompactWidthAndSevenDestinations_WhenAHiddenOneIsChosenThroughMore_ThenItsIndexIsReported',
    (tester) async {
      var selected = -1;
      await pumpWith(
        tester,
        const Size(400, 800),
        onSelected: (index) => selected = index,
      );

      await tester.tap(find.text(moreLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();

      expect(selected, 6);
    },
  );

  testWidgets(
    'GivenCompactWidthAndAHiddenDestinationSelected_WhenRendered_ThenMoreIsSelected',
    (tester) async {
      await pumpWith(tester, const Size(400, 800), selectedIndex: 6);

      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.selectedIndex, 4);
    },
  );

  testWidgets(
    'GivenCompactWidthAndFiveDestinations_WhenRendered_ThenThereIsNoMore',
    (tester) async {
      await pumpWith(
        tester,
        const Size(400, 800),
        items: admin.take(5).toList(),
      );

      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(find.text(moreLabel), findsNothing);
    },
  );

  testWidgets(
    'GivenAWindowExactly1024Wide_WhenRendered_ThenTheRailIsCollapsed',
    (tester) async {
      await pumpWith(tester, const Size(1024, 800));

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isFalse);
    },
  );

  testWidgets(
    'GivenExpandedWidth_WhenRendered_ThenTheBrandShowsTheMarkAndTheName',
    (tester) async {
      await pumpWith(tester, const Size(1400, 900));

      final mark = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'assets/brand/mark.png',
      );
      expect(mark, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('Heimdall'),
        ),
        findsOneWidget,
      );
    },
  );

  for (final size in <Size>[const Size(400, 800), const Size(800, 800)]) {
    testWidgets(
      'GivenALeadingControl_WhenRenderedAt${size.width.toInt()}_ThenBackAndActionsAreInTheAppBarInsideTheWindow',
      (tester) async {
        await pumpWith(
          tester,
          size,
          leading: const Icon(Icons.arrow_back, key: Key('back')),
          actions: const <Widget>[Icon(Icons.search, key: Key('action'))],
        );

        final window = Offset.zero & size;
        for (final key in const <Key>[Key('back'), Key('action')]) {
          final control = find.byKey(key);
          expect(
            find.descendant(of: find.byType(AppBar), matching: control),
            findsOneWidget,
          );
          final rect = tester.getRect(control);
          expect(rect.left, greaterThanOrEqualTo(window.left), reason: '$key');
          expect(rect.top, greaterThanOrEqualTo(window.top), reason: '$key');
          expect(rect.right, lessThanOrEqualTo(window.right), reason: '$key');
          expect(rect.bottom, lessThanOrEqualTo(window.bottom), reason: '$key');
        }
      },
    );
  }

  testWidgets(
    'GivenExpandedWidthAndOneDestination_WhenRendered_ThenTheContentStillFloatsOnItsPanel',
    (tester) async {
      final errors = await _errorsDuring(
        () => pumpWith(
          tester,
          const Size(1400, 900),
          items: admin.take(1).toList(),
        ),
      );

      expect(errors, isEmpty);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(BifrostPanel), findsOneWidget);
      expect(find.text('content'), findsOneWidget);
    },
  );

  // No title, leading or actions: there is no app bar, so only the shell's own
  // SafeArea keeps the body off the device's insets.
  for (final width in <double>[400, 800, 1400]) {
    testWidgets(
      'GivenAnyWidthAndADeviceInset_WhenRendered_ThenTheBodyIsClearOfItAt${width.toInt()}',
      (tester) async {
        const height = 900.0;
        await pumpWith(
          tester,
          Size(width, height),
          title: null,
          padding: const EdgeInsets.only(top: 40, bottom: 30),
          body: const SizedBox.expand(key: Key('body')),
        );

        final body = tester.getRect(find.byKey(const Key('body')));
        expect(body.top, greaterThanOrEqualTo(40));
        if (width < 600) {
          // The bar takes the bottom inset; the body stops at the bar and is
          // not given the inset a second time.
          final bar = tester.getRect(find.byType(NavigationBar));
          expect(body.bottom, bar.top);
          final item = tester.getRect(find.byType(NavigationDestination).first);
          expect(item.bottom, lessThanOrEqualTo(height - 30));
        } else {
          expect(body.bottom, lessThanOrEqualTo(height - 30));
        }
      },
    );
  }

  testWidgets(
    'GivenCompactWidthAndAVisibleDestinationSelected_WhenRendered_ThenThatOneIsSelectedAndMoreIsNot',
    (tester) async {
      await pumpWith(tester, const Size(400, 800), selectedIndex: 2);

      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.selectedIndex, 2);
    },
  );

  for (final hidden in <int>[4, 5, 6]) {
    testWidgets(
      'GivenCompactWidthAndSevenDestinations_WhenHiddenDestination${hidden}IsChosenThroughMore_ThenItsOriginalIndexIsReported',
      (tester) async {
        var selected = -1;
        await pumpWith(
          tester,
          const Size(400, 800),
          onSelected: (index) => selected = index,
        );

        await tester.tap(find.text(moreLabel));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text(admin[hidden].label),
          ),
        );
        await tester.pumpAndSettle();

        expect(selected, hidden);
      },
    );
  }

  for (final (name, size, bar, rail) in <(String, Size, bool, bool)>[
    ('Compact', const Size(400, 800), true, false),
    ('Medium', const Size(800, 800), false, true),
  ]) {
    testWidgets(
      'Given${name}WidthAndOneDestination_WhenRendered_ThenThereIsNoNavigationAndNothingAsserts',
      (tester) async {
        final errors = await _errorsDuring(
          () => pumpWith(tester, size, items: admin.take(1).toList()),
        );

        expect(errors, isEmpty);
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.text(moreLabel), findsNothing);
        expect(find.text('content'), findsOneWidget);
      },
    );

    testWidgets(
      'Given${name}WidthAndTwoDestinations_WhenRendered_ThenTheRightNavigationShowsWithoutMore',
      (tester) async {
        final errors = await _errorsDuring(
          () => pumpWith(tester, size, items: admin.take(2).toList()),
        );

        expect(errors, isEmpty);
        expect(find.byType(NavigationBar), bar ? findsOneWidget : findsNothing);
        expect(
          find.byType(NavigationRail),
          rail ? findsOneWidget : findsNothing,
        );
        expect(find.text(moreLabel), findsNothing);
      },
    );
  }

  testWidgets(
    'GivenMediumWidthAndSevenDestinations_WhenRendered_ThenEveryRailLabelIsWhole',
    (tester) async {
      await pumpWith(tester, const Size(800, 900));

      for (final destination in admin) {
        final label = find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text(destination.label),
        );
        expect(label, findsOneWidget, reason: destination.label);
        // The label laid out again in the app's typeface, in the width, the
        // lines and the text scale the rail gives it.
        final drawn = tester.renderObject<RenderParagraph>(label);
        final text = TextPainter(
          text: TextSpan(
            text: destination.label,
            style: withRealMetrics(drawn.text.style!),
          ),
          textDirection: drawn.textDirection,
          textAlign: drawn.textAlign,
          textScaler: drawn.textScaler,
          maxLines: drawn.maxLines,
        )..layout(maxWidth: drawn.constraints.maxWidth);
        addTearDown(text.dispose);
        expect(text.didExceedMaxLines, isFalse, reason: destination.label);
      }
    },
  );
}

/// Runs [body] and returns what it reported to [FlutterError.onError], such
/// as a `RenderFlex` overflow.
Future<List<FlutterErrorDetails>> _errorsDuring(
  Future<void> Function() body,
) async {
  final errors = <FlutterErrorDetails>[];
  final reportError = FlutterError.onError;
  FlutterError.onError = errors.add;
  try {
    await body();
  } finally {
    FlutterError.onError = reportError;
  }

  return errors;
}
