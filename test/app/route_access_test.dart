import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/route_access.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';

void main() {
  // Every signed-in caller has a home, an account, and — so AF-07d cannot
  // loop — the refusal screen itself.
  for (final path in <String>['/', '/profile', '/profile/security']) {
    for (final role in Role.values) {
      test('Given${role.name}_WhenAsking${path}_ThenItIsAllowed', () {
        // Given / When
        final allowed = roleMayReach(role: role, path: path);

        // Then
        expect(allowed, isTrue);
      });
    }
  }

  test('GivenAnyRole_WhenAskingTheRefusalScreen_ThenItIsAllowed', () {
    // Given / When / Then
    for (final role in Role.values) {
      expect(roleMayReach(role: role, path: '/not-available'), isTrue);
    }
  });

  // Scope listing: all scopes for a System Admin, owned ones for a Scope
  // Admin, hidden for a User.
  test('GivenSystemAdmin_WhenAskingScopes_ThenItIsAllowed', () {
    // Given / When
    final allowed = roleMayReach(role: Role.systemAdmin, path: '/scopes');

    // Then
    expect(allowed, isTrue);
  });

  test('GivenScopeAdmin_WhenAskingScopes_ThenItIsAllowed', () {
    // Given / When
    final allowed = roleMayReach(role: Role.scopeAdmin, path: '/scopes');

    // Then
    expect(allowed, isTrue);
  });

  test('GivenUser_WhenAskingScopes_ThenItIsRefused', () {
    // Given / When
    final allowed = roleMayReach(role: Role.user, path: '/scopes');

    // Then
    expect(allowed, isFalse);
  });

  test('GivenUser_WhenAskingAScopesSubRoute_ThenItIsRefused', () {
    // Given / When
    final allowed = roleMayReach(
      role: Role.user,
      path: '/scopes/scope-id/persons',
    );

    // Then
    expect(allowed, isFalse);
  });

  // FR-BI-04: a customer, a Scope Admin, creates their own scopes; the API
  // refuses one who holds no account.
  test('GivenScopeAdmin_WhenAskingCreateScope_ThenItIsAllowed', () {
    // Given / When
    final allowed = roleMayReach(role: Role.scopeAdmin, path: '/scopes/new');

    // Then
    expect(allowed, isTrue);
  });

  test('GivenUser_WhenAskingCreateScope_ThenItIsRefused', () {
    // Given / When
    final allowed = roleMayReach(role: Role.user, path: '/scopes/new');

    // Then
    expect(allowed, isFalse);
  });

  // UI-48: a customer's billing page; only a Scope Admin can hold an account.
  test('GivenScopeAdmin_WhenAskingBilling_ThenItIsAllowed', () {
    // Given / When
    final allowed = roleMayReach(role: Role.scopeAdmin, path: '/billing');

    // Then
    expect(allowed, isTrue);
  });

  for (final role in <Role>[Role.systemAdmin, Role.user]) {
    test('Given${role.name}_WhenAskingBilling_ThenItIsRefused', () {
      // Given / When
      final allowed = roleMayReach(role: role, path: '/billing');

      // Then
      expect(allowed, isFalse);
    });
  }

  test('GivenSystemAdmin_WhenAskingCreateScope_ThenItIsAllowed', () {
    // Given / When
    final allowed = roleMayReach(role: Role.systemAdmin, path: '/scopes/new');

    // Then
    expect(allowed, isTrue);
  });

  // UC-43 excludes a Scope Admin on purpose.
  test('GivenASystemAdmin_WhenErasureRequestsAsked_ThenTheyAreReachable', () {
    // Given / When
    final allowed = roleMayReach(
      role: Role.systemAdmin,
      path: '/erasure-requests',
    );

    // Then
    expect(allowed, isTrue);
  });

  for (final role in <Role>[Role.scopeAdmin, Role.user]) {
    test('Given${role.name}_WhenErasureRequestsAsked_ThenTheyAreNot', () {
      // Given / When
      final allowed = roleMayReach(role: role, path: '/erasure-requests');

      // Then
      expect(allowed, isFalse);
    });
  }

  // UC-48: the trail has no scope column, so only a System Admin reads it.
  test(
    'GivenEachRole_WhenAskingForTheAuditLog_ThenOnlyASystemAdminMayReachIt',
    () {
      // Given / When / Then
      expect(roleMayReach(role: Role.systemAdmin, path: '/audit-log'), isTrue);
      expect(roleMayReach(role: Role.scopeAdmin, path: '/audit-log'), isFalse);
      expect(roleMayReach(role: Role.user, path: '/audit-log'), isFalse);
    },
  );

  test(
    'GivenEachRole_WhenAskingForSystemSettings_ThenOnlyASystemAdminMayReachIt',
    () {
      // Given / When / Then
      for (final path in <String>[
        '/system-settings',
        '/system-settings/invitations',
        '/system-settings/waiting-list',
      ]) {
        expect(roleMayReach(role: Role.systemAdmin, path: path), isTrue);
        expect(roleMayReach(role: Role.scopeAdmin, path: path), isFalse);
        expect(roleMayReach(role: Role.user, path: path), isFalse);
      }
    },
  );

  // The health screen is gone: /health is a route nobody has built, so the
  // guard no longer has an opinion about it (the console shows API health).
  test('GivenAnyRole_WhenAskingHealth_ThenTheGuardHasNoRuleForIt', () {
    // Given / When / Then
    for (final role in Role.values) {
      expect(roleMayReach(role: role, path: '/health'), isTrue);
    }
  });

  // A route nobody has built is the error screen's business: answering "not
  // for your role" would be a guess about a screen that does not exist.
  test('GivenAnyRole_WhenAskingAnUnknownRoute_ThenItIsAllowed', () {
    // Given / When
    final allowed = roleMayReach(role: Role.user, path: '/nothing-here');

    // Then
    expect(allowed, isTrue);
  });

  test('GivenAScopeAdmin_WhenSignInSettingsAsked_ThenItIsReachable', () {
    // Given / When
    final allowed = roleMayReach(
      role: Role.scopeAdmin,
      path: '/scopes/scope-id/sign-in-settings',
    );

    // Then
    expect(allowed, isTrue);
  });

  test('GivenAUser_WhenSignInSettingsAsked_ThenItIsNot', () {
    // Given / When
    final allowed = roleMayReach(
      role: Role.user,
      path: '/scopes/scope-id/sign-in-settings',
    );

    // Then
    expect(allowed, isFalse);
  });

  test('GivenASystemAdmin_WhenSystemAdminsAsked_ThenTheyAreReachable', () {
    // Given / When
    final allowed = roleMayReach(
      role: Role.systemAdmin,
      path: '/system-admins',
    );

    // Then
    expect(allowed, isTrue);
  });

  for (final role in <Role>[Role.scopeAdmin, Role.user]) {
    test('Given${role.name}_WhenSystemAdminsAsked_ThenTheyAreNot', () {
      // Given / When
      final allowed = roleMayReach(role: role, path: '/system-admins');

      // Then
      expect(allowed, isFalse);
    });
  }

  test('GivenASystemAdmin_WhenAPersonPageAsked_ThenItIsReachable', () {
    // Given / When
    final allowed = roleMayReach(role: Role.systemAdmin, path: '/persons/p1');

    // Then
    expect(allowed, isTrue);
  });

  for (final role in <Role>[Role.scopeAdmin, Role.user]) {
    test('Given${role.name}_WhenAPersonPageAsked_ThenItIsNot', () {
      // Given / When
      final allowed = roleMayReach(role: role, path: '/persons/p1');

      // Then
      expect(allowed, isFalse);
    });
  }

  // #156 — the person page sits under the System Admins listing now.
  test('GivenASystemAdmin_WhenAListedPersonPageAsked_ThenItIsReachable', () {
    // Given / When
    final allowed = roleMayReach(
      role: Role.systemAdmin,
      path: '/system-admins/p1',
    );

    // Then
    expect(allowed, isTrue);
  });

  for (final role in <Role>[Role.scopeAdmin, Role.user]) {
    test('Given${role.name}_WhenAListedPersonPageAsked_ThenItIsNot', () {
      // Given / When
      final allowed = roleMayReach(role: role, path: '/system-admins/p1');

      // Then
      expect(allowed, isFalse);
    });
  }
}
