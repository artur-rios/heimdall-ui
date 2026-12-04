import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/route_access.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/home/presentation/destinations.dart';

void main() {
  // Navigation never offers what the route guard would refuse, and never
  // hides what it allows: the two read the same Authorization Matrix.
  for (final role in Role.values) {
    test('GivenARole_WhenNavigationIsBuilt_ThenItMatchesTheGuard: $role', () {
      // Given
      final principal = Principal(id: 'p', email: '', role: role);

      // When
      final routes = destinationsFor(principal)
          .map((destination) => destination.route)
          .toSet();

      // Then
      for (final route in <String>[
        '/',
        '/scopes',
        '/profile',
        '/erasure-requests',
        '/audit-log',
      ]) {
        expect(
          routes.contains(route),
          roleMayReach(role: role, path: route),
          reason: '$route for $role',
        );
      }
    });
  }

  test(
    'GivenASystemAdmin_WhenNavigationIsBuilt_ThenErasureRequestsIsOffered',
    () {
      // Given
      const principal = Principal(id: 'p', email: '', role: Role.systemAdmin);

      // When
      final routes = destinationsFor(principal).map((d) => d.route);

      // Then
      expect(routes, contains('/erasure-requests'));
    },
  );

  test('GivenACustomer_WhenNavigating_ThenBillingFollowsScopes', () {
    // Given
    const principal = Principal(
      id: 'p',
      email: '',
      role: Role.scopeAdmin,
      isCustomer: true,
    );

    // When
    final routes = destinationsFor(principal).map((d) => d.route).toList();

    // Then
    expect(routes.indexOf('/billing'), routes.indexOf('/scopes') + 1);
    expect(roleMayReach(role: principal.role, path: '/billing'), isTrue);
  });

  test('GivenAScopeAdminWithoutAccount_ThenNoBilling', () {
    // Given
    const principal = Principal(id: 'p', email: '', role: Role.scopeAdmin);

    // When
    final routes = destinationsFor(principal).map((d) => d.route);

    // Then
    expect(routes, isNot(contains('/billing')));
  });

  test('GivenAScopeAdmin_WhenNavigationIsBuilt_ThenErasureRequestsIsNot', () {
    // Given
    const principal = Principal(id: 'p', email: '', role: Role.scopeAdmin);

    // When
    final routes = destinationsFor(principal).map((d) => d.route);

    // Then
    expect(routes, isNot(contains('/erasure-requests')));
  });

  test(
    'GivenAnyRole_WhenNavigationIsBuilt_ThenNoHealthDestinationIsOffered',
    () {
      // Given / When / Then
      for (final role in Role.values) {
        final principal = Principal(id: 'p', email: '', role: role);
        final destinations = destinationsFor(principal);

        expect(destinations.map((d) => d.route), isNot(contains('/health')));
        expect(destinations.map((d) => d.label), isNot(contains('Health')));
      }
    },
  );

  test('GivenASystemAdmin_WhenNavigationIsBuilt_ThenTheAuditLogIsOffered', () {
    // Given
    const principal = Principal(id: 'p', email: '', role: Role.systemAdmin);

    // When
    final destinations = destinationsFor(principal);

    // Then
    expect(
      destinations.where((d) => d.label == 'Audit log').map((d) => d.route),
      <String>['/audit-log'],
    );
  });

  test('GivenAScopeAdmin_WhenNavigationIsBuilt_ThenTheAuditLogIsNot', () {
    // Given
    const principal = Principal(id: 'p', email: '', role: Role.scopeAdmin);

    // When
    final routes = destinationsFor(principal).map((d) => d.route);

    // Then
    expect(routes, isNot(contains('/audit-log')));
  });

  test('GivenASystemAdmin_WhenNavigationIsBuilt_ThenSystemSettingsFollowsTheAuditLog', () {
    // Given
    const principal = Principal(id: 'p', email: '', role: Role.systemAdmin);

    // When
    final labels = destinationsFor(principal).map((d) => d.label).toList();

    // Then
    expect(labels.indexOf('System settings'), labels.indexOf('Audit log') + 1);
    expect(
      destinationsFor(principal)
          .where((d) => d.label == 'System settings')
          .map((d) => d.route),
      <String>['/system-settings'],
    );
  });

  for (final role in <Role>[Role.scopeAdmin, Role.user]) {
    test(
      'GivenANonSystemAdmin_WhenNavigationIsBuilt_ThenNoSystemSettings: $role',
      () {
        // Given
        final principal = Principal(id: 'p', email: '', role: role);

        // When
        final routes = destinationsFor(principal).map((d) => d.route);

        // Then
        expect(routes, isNot(contains('/system-settings')));
      },
    );
  }

  for (final role in Role.values) {
    test('GivenARole_WhenNavigationIsBuilt_ThenAboutIsLast: $role', () {
      // Given
      final principal = Principal(id: 'p', email: '', role: role);

      // When
      final routes = destinationsFor(principal).map((d) => d.route).toList();

      // Then
      expect(routes.last, '/about');
    });
  }
}
