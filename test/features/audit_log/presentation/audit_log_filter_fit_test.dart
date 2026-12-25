import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/audit_log/domain/audit_entry.dart';
import 'package:heimdall_ui/features/audit_log/domain/audit_log_repository.dart';
import 'package:heimdall_ui/features/audit_log/presentation/audit_log_screen.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';
import '../../../support/real_metrics.dart';

class _MockAuditLogRepository extends Mock implements AuditLogRepository {}

/// Whether the filter bar's hint fits is a question of the real typeface's
/// metrics: the room the field gives the hint is read from the layout, and
/// the hint is measured in the app's typeface (see `loadRealMetrics`); the
/// test engine's square glyphs would answer it wrongly.
void main() {
  setUpAll(() async {
    registerFallbackValue(const AuditLogFilter());
    await loadRealMetrics();
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final width in <double>[768, 1440]) {
    testWidgets(
      'GivenAWindow${width.toInt()}Wide_WhenTheFiltersShow_ThenTheActionHintIsShownWhole',
      (tester) async {
        // Given
        final repository = _MockAuditLogRepository();
        when(
          () => repository.list(
            filter: any(named: 'filter'),
            pageNumber: any(named: 'pageNumber'),
            pageSize: any(named: 'pageSize'),
          ),
        ).thenAnswer(
          (_) async => const Success<envelope.Page<AuditEntry>>(
            envelope.Page<AuditEntry>(
              items: <AuditEntry>[
                AuditEntry(
                  id: 'a1',
                  action: 'UpdatePersonCommand',
                  succeeded: true,
                ),
              ],
              pageNumber: 1,
              pageSize: 20,
              totalItems: 1,
              totalPages: 1,
            ),
          ),
        );

        // When
        await pumpApp(
          tester,
          size: Size(width, 900),
          store: InMemoryTokenStore(),
          token: testToken(testJwt(sub: 'person-9')),
          overrides: <Override>[
            auditLogRepositoryProvider.overrideWithValue(repository),
          ],
          routerFor: (_) => GoRouter(
            initialLocation: '/audit-log',
            routes: <RouteBase>[
              GoRoute(
                path: '/audit-log',
                builder: (context, state) => const AuditLogScreen(),
              ),
            ],
          ),
        );

        // Then
        final hint = tester.renderObject<RenderParagraph>(
          find.text('e.g. CreateScopeCommand'),
        );
        final drawn = TextPainter(
          text: TextSpan(
            text: hint.text.toPlainText(),
            style: withRealMetrics(hint.text.style!),
          ),
          textDirection: TextDirection.ltr,
          textScaler: hint.textScaler,
        )..layout();
        addTearDown(drawn.dispose);
        expect(drawn.width, lessThanOrEqualTo(hint.constraints.maxWidth));
      },
    );
  }
}
