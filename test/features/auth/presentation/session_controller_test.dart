import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/entry/entry_link.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/google_sign_in_gateway.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

/// A store the platform cannot use — a locked keyring, a key lost to a backup
/// restore.
class _BrokenTokenStore implements TokenStore {
  @override
  Future<AuthToken?> read() async => throw StateError('keyring locked');

  @override
  Future<void> write(AuthToken token) async =>
      throw StateError('keyring locked');

  @override
  Future<void> clear() async => throw StateError('keyring locked');
}

/// Google's half, faked. No test reaches Google's SDK.
class _FakeGoogleSignInGateway implements GoogleSignInGateway {
  _FakeGoogleSignInGateway({
    this.signOutError,
    this.signOutHangs = false,
    this.attempt = const GoogleSignInCancelled(),
  });

  /// What Google's own flow produces when run.
  final GoogleSignInAttempt attempt;

  int signOuts = 0;

  /// What Google's sign-out throws, if anything — as the plugin can, offline
  /// on the web or when the platform refuses to clear its credential.
  final Object? signOutError;

  /// Whether Google's sign-out never answers at all.
  final bool signOutHangs;

  @override
  GoogleSignInAvailability get availability =>
      GoogleSignInAvailability.interactive;

  @override
  Future<void> initialize() async {}

  @override
  Stream<GoogleIdTokenObtained> get idTokens =>
      const Stream<GoogleIdTokenObtained>.empty();

  @override
  Future<GoogleSignInAttempt> obtainIdToken() async => attempt;

  @override
  Future<void> signOut() async {
    signOuts++;

    if (signOutHangs) {
      return Completer<void>().future;
    }

    if (signOutError case final error?) {
      throw error;
    }
  }
}

/// A token whose payload claims the System Admin role, so the principal read
/// from it is something the guards can be asserted against.
final String _systemAdminJwt = testJwt(
  sub: '6f1d3a00-0000-0000-0000-000000000001',
);

void main() {
  late _MockAuthRepository repository;
  late InMemoryTokenStore store;

  AuthToken tokenFor(String value) =>
      AuthToken(value: value, expiresAt: DateTime.utc(2030));

  ProviderContainer containerWith({String? scopeId}) {
    final container = testContainer(
      store: store,
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(repository),
        scopeSourceProvider.overrideWithValue(FixedScopeSource(scopeId)),
      ],
    );

    return container;
  }

  /// A container whose session already holds a challenge, which is where every
  /// UI-02 flow starts.
  Future<ProviderContainer> challengedContainer({
    List<String> methods = const <String>['Totp'],
  }) async {
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => Success<LoginOutcome>(
        TwoFactorRequired(
          challengeToken: 'challenge',
          availableMethods: methods,
        ),
      ),
    );
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    // Settle the start-up read first, so it cannot land on the challenge.
    await controller.restore();
    await controller.signIn(email: 'a@b.c', password: 'secret');

    return container;
  }

  /// A container whose session is a restored Google one, told to Google
  /// through [gateway].
  Future<ProviderContainer> googleSession(
    _FakeGoogleSignInGateway gateway,
  ) async {
    await store.write(
      AuthToken(
        value: _systemAdminJwt,
        expiresAt: DateTime.utc(2030),
        viaGoogle: true,
      ),
    );
    final container = await sessionContainer(
      store: store,
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(repository),
        scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
        googleSignInGatewayProvider.overrideWithValue(gateway),
      ],
    );

    return container;
  }

  setUp(() {
    repository = _MockAuthRepository();
    store = InMemoryTokenStore();
  });

  // The scope belongs to the calling application, as it does for Google.
  test('GivenAConfiguredScope_WhenSignedIn_ThenTheScopeIsHandedOn', () async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: 'scope-public-id',
      ),
    ).thenAnswer(
      (_) async => Success<LoginOutcome>(LoggedIn(tokenFor(_systemAdminJwt))),
    );
    final container = containerWith(scopeId: 'scope-public-id');

    // When
    await container
        .read(sessionControllerProvider.notifier)
        .signIn(email: 'a@b.c', password: 'secret');

    // Then
    verify(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: 'scope-public-id',
      ),
    ).called(1);
  });

  test('GivenNoScope_WhenSignedIn_ThenNoScopeIsHandedOn', () async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => Success<LoginOutcome>(LoggedIn(tokenFor(_systemAdminJwt))),
    );
    final container = containerWith();

    // When
    await container
        .read(sessionControllerProvider.notifier)
        .signIn(email: 'a@b.c', password: 'secret');

    // Then
    verify(
      () => repository.login(email: 'a@b.c', password: 'secret', scopeId: null),
    ).called(1);
  });

  test(
    'GivenValidCredentials_WhenSignedIn_ThenSessionIsAuthenticated',
    () async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => Success<LoginOutcome>(LoggedIn(tokenFor(_systemAdminJwt))),
      );
      final container = containerWith();

      // When
      await container
          .read(sessionControllerProvider.notifier)
          .signIn(email: 'a@b.c', password: 'secret');

      // Then
      final state = container.read(sessionControllerProvider);
      expect(state, isA<Authenticated>());
      expect((state as Authenticated).principal.role, Role.systemAdmin);
      expect((await store.read())?.value, _systemAdminJwt);
    },
  );

  test('GivenTwoFactorRequired_WhenSignedIn_ThenSessionIsChallenged', () async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => const Success<LoginOutcome>(
        TwoFactorRequired(
          challengeToken: 'challenge',
          availableMethods: <String>['Totp'],
        ),
      ),
    );
    final container = containerWith();

    // When
    await container
        .read(sessionControllerProvider.notifier)
        .signIn(email: 'a@b.c', password: 'secret');

    // Then
    final state = container.read(sessionControllerProvider);
    expect(state, isA<Challenged>());
    expect((state as Challenged).challengeToken, 'challenge');
    expect(await store.read(), isNull);
  });

  // AF-01d — the API could not be reached; nothing about the session changes.
  test(
    'GivenTransportFailure_WhenSignedIn_ThenNetworkFailureIsReturned',
    () async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => const FailureResult<LoginOutcome>(
          Failure(kind: FailureKind.network, errors: <String>[]),
        ),
      );
      final container = containerWith();

      // When
      final result = await container
          .read(sessionControllerProvider.notifier)
          .signIn(email: 'a@b.c', password: 'secret');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
      expect(await store.read(), isNull);
    },
  );

  test(
    'GivenChallengedSession_WhenCodeAccepted_ThenSessionIsAuthenticated',
    () async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => const Success<LoginOutcome>(
          TwoFactorRequired(
            challengeToken: 'challenge',
            availableMethods: <String>['Totp'],
          ),
        ),
      );
      when(
        () => repository.verifySecondFactor(
          challengeToken: 'challenge',
          code: '123456',
          isRecoveryCode: false,
        ),
      ).thenAnswer((_) async => Success<AuthToken>(tokenFor(_systemAdminJwt)));
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.signIn(email: 'a@b.c', password: 'secret');

      // When
      await controller.submitSecondFactor('123456');

      // Then
      expect(container.read(sessionControllerProvider), isA<Authenticated>());
    },
  );

  test(
    'GivenNoChallengeInProgress_WhenSecondFactorSubmitted_ThenItIsRejected',
    () async {
      // Given
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await container.read(sessionControllerProvider.notifier).signOut();

      // When
      final result = await controller.submitSecondFactor('123456');

      // Then
      expect(result.isSuccess, isFalse);
      verifyNever(
        () => repository.verifySecondFactor(
          challengeToken: any(named: 'challengeToken'),
          code: any(named: 'code'),
          isRecoveryCode: any(named: 'isRecoveryCode'),
        ),
      );
    },
  );

  test(
    'GivenInvalidCredentials_WhenSignedIn_ThenSessionStaysUnauthenticated',
    () async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'wrong',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => const FailureResult<LoginOutcome>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['Invalid credentials'],
          ),
        ),
      );
      final container = containerWith();

      // When
      final result = await container
          .read(sessionControllerProvider.notifier)
          .signIn(email: 'a@b.c', password: 'wrong');

      // Then
      expect(result.isSuccess, isFalse);
      expect(result.failureOrNull?.errors, <String>['Invalid credentials']);
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    },
  );

  test('GivenAuthenticatedSession_WhenSignedOut_ThenTokenIsCleared', () async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => Success<LoginOutcome>(LoggedIn(tokenFor(_systemAdminJwt))),
    );
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.signIn(email: 'a@b.c', password: 'secret');

    // When
    await controller.signOut();

    // Then
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    expect(await store.read(), isNull);
  });

  test(
    'GivenStoredValidToken_WhenRestored_ThenSessionIsAuthenticated',
    () async {
      // Given
      await store.write(tokenFor(_systemAdminJwt));
      final container = containerWith();

      // When
      await container.read(sessionControllerProvider.notifier).restore();

      // Then
      expect(container.read(sessionControllerProvider), isA<Authenticated>());
    },
  );

  test('GivenStoredExpiredToken_WhenRestored_ThenItIsDiscarded', () async {
    // Given
    await store.write(
      AuthToken(value: _systemAdminJwt, expiresAt: DateTime.utc(2000)),
    );
    final container = containerWith();

    // When
    await container.read(sessionControllerProvider.notifier).restore();

    // Then
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    expect(await store.read(), isNull);
  });

  // AF-02a — a wrong code is the user's problem to fix, not the challenge's end.
  test('GivenWrongCode_WhenSubmitted_ThenTheChallengeSurvives', () async {
    // Given
    final container = await challengedContainer();
    final controller = container.read(sessionControllerProvider.notifier);
    when(
      () => repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '000000',
        isRecoveryCode: false,
      ),
    ).thenAnswer(
      (_) async => const FailureResult<AuthToken>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['The code is incorrect.'],
        ),
      ),
    );

    // When
    final result = await controller.submitSecondFactor('000000');

    // Then
    expect(result.failureOrNull?.errors, <String>['The code is incorrect.']);
    expect(container.read(sessionControllerProvider), isA<Challenged>());
  });

  // AF-02b — a challenge the API will not accept again cannot be retried.
  test(
    'GivenExpiredChallenge_WhenSubmitted_ThenTheChallengeIsDiscarded',
    () async {
      // Given
      final container = await challengedContainer();
      final controller = container.read(sessionControllerProvider.notifier);
      when(
        () => repository.verifySecondFactor(
          challengeToken: 'challenge',
          code: '123456',
          isRecoveryCode: false,
        ),
      ).thenAnswer(
        (_) async => const FailureResult<AuthToken>(
          Failure(
            kind: FailureKind.unauthorized,
            errors: <String>['The challenge has expired.'],
          ),
        ),
      );

      // When
      await controller.submitSecondFactor('123456');

      // Then
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    },
  );

  // AF-02c — the choice belongs to the challenge, so it outlives a rebuild.
  test('GivenSeveralMethods_WhenOneIsChosen_ThenItIsRemembered', () async {
    // Given
    final container = await challengedContainer(
      methods: const <String>['Totp', 'Email'],
    );

    // When
    container.read(sessionControllerProvider.notifier).chooseMethod('Email');

    // Then
    final state = container.read(sessionControllerProvider) as Challenged;
    expect(state.methodInUse, 'Email');
  });

  // AF-02c — the API decides what is on offer; nothing else may be selected.
  test('GivenUnofferedMethod_WhenChosen_ThenTheChoiceIsIgnored', () async {
    // Given
    final container = await challengedContainer();

    // When
    container.read(sessionControllerProvider.notifier).chooseMethod('Carrier');

    // Then
    final state = container.read(sessionControllerProvider) as Challenged;
    expect(state.methodInUse, 'Totp');
  });

  // AF-02d — the recovery code is flagged so it reaches the right API field.
  test('GivenRecoveryCode_WhenSubmitted_ThenItIsSentAsOne', () async {
    // Given
    final container = await challengedContainer();
    final controller = container.read(sessionControllerProvider.notifier);
    when(
      () => repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: 'recovery-code',
        isRecoveryCode: true,
      ),
    ).thenAnswer((_) async => Success<AuthToken>(tokenFor(_systemAdminJwt)));

    // When
    await controller.submitSecondFactor('recovery-code', isRecoveryCode: true);

    // Then
    verify(
      () => repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: 'recovery-code',
        isRecoveryCode: true,
      ),
    ).called(1);
  });

  // AF-02e — leaving ends the challenge, and it was never persisted.
  test(
    'GivenChallengedSession_WhenAbandoned_ThenSessionIsUnauthenticated',
    () async {
      // Given
      final container = await challengedContainer();

      // When
      container.read(sessionControllerProvider.notifier).abandonChallenge();

      // Then
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
      expect(await store.read(), isNull);
    },
  );

  // AF-02e — abandoning is only ever about a challenge; a real session stands.
  test(
    'GivenAuthenticatedSession_WhenAbandonCalled_ThenSessionStands',
    () async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => Success<LoginOutcome>(LoggedIn(tokenFor(_systemAdminJwt))),
      );
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.signIn(email: 'a@b.c', password: 'secret');

      // When
      controller.abandonChallenge();

      // Then
      expect(container.read(sessionControllerProvider), isA<Authenticated>());
    },
  );

  test('GivenMalformedToken_WhenPrincipalRead_ThenRoleFallsBackToUser', () {
    // Given
    final token = AuthToken(value: 'not-a-jwt', expiresAt: DateTime.utc(2030));

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.role, Role.user);
    expect(principal.id, isEmpty);
  });

  // AF-07e — a token rejected mid-session ends it, and the state remembers
  // that it ended rather than that the user left.
  test(
    'GivenARejectedToken_WhenSignedOutAsExpired_ThenTheReasonIsKept',
    () async {
      // Given
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.signOut(expired: true);

      // Then
      final state = container.read(sessionControllerProvider);
      expect((state as Unauthenticated).sessionExpired, isTrue);
    },
  );

  test('GivenADeliberateSignOut_WhenSignedOut_ThenNoReasonIsKept', () async {
    // Given
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.signOut();

    // Then
    final state = container.read(sessionControllerProvider);
    expect((state as Unauthenticated).sessionExpired, isFalse);
  });

  // AF-07g — an expired stored token is discarded at start-up, and the API is
  // never asked about it.
  test('GivenAnExpiredStoredToken_WhenRestored_ThenItIsDiscarded', () async {
    // Given
    await store.write(
      AuthToken(value: _systemAdminJwt, expiresAt: DateTime.utc(2000)),
    );
    final container = containerWith();

    // When
    await container.read(sessionControllerProvider.notifier).restore();

    // Then
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    expect(await store.read(), isNull);
    verifyZeroInteractions(repository);
  });

  // UI-06 sign out — a Google session ends at the API and at Google too.
  test('GivenAGoogleSession_WhenSignedOut_ThenGoogleIsToldAsWell', () async {
    // Given
    final gateway = _FakeGoogleSignInGateway();
    final store = InMemoryTokenStore();
    await store.write(
      AuthToken(
        value: _systemAdminJwt,
        expiresAt: DateTime.utc(2030),
        viaGoogle: true,
      ),
    );
    final repository = _MockAuthRepository();
    when(repository.signOutFromGoogle)
        .thenAnswer((_) async => const Success<void>(null));
    final container = testContainer(
      store: store,
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(repository),
        scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
        googleSignInGatewayProvider.overrideWithValue(gateway),
      ],
    );
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.signOut();

    // Then
    verify(repository.signOutFromGoogle).called(1);
    expect(gateway.signOuts, 1);
  });

  // A password session has no Google half, so nothing is told about it.
  test('GivenAPasswordSession_WhenSignedOut_ThenGoogleIsNotCalled', () async {
    // Given
    final gateway = _FakeGoogleSignInGateway();
    final store = InMemoryTokenStore();
    await store.write(
      AuthToken(value: _systemAdminJwt, expiresAt: DateTime.utc(2030)),
    );
    final repository = _MockAuthRepository();
    final container = testContainer(
      store: store,
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(repository),
        scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
        googleSignInGatewayProvider.overrideWithValue(gateway),
      ],
    );
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.signOut();

    // Then
    verifyNever(repository.signOutFromGoogle);
    expect(gateway.signOuts, 0);
  });

  // The local session must end even when the API refuses to end its half —
  // that is the part this side actually controls.
  test(
    'GivenARefusedGoogleSignOut_WhenSignedOut_ThenTheSessionStillEnds',
    () async {
      // Given
      final gateway = _FakeGoogleSignInGateway();
      final store = InMemoryTokenStore();
      await store.write(
        AuthToken(
          value: _systemAdminJwt,
          expiresAt: DateTime.utc(2030),
          viaGoogle: true,
        ),
      );
      final repository = _MockAuthRepository();
      when(repository.signOutFromGoogle).thenAnswer(
        (_) async => const FailureResult<void>(
          Failure(kind: FailureKind.unauthorized, errors: <String>['No.']),
        ),
      );
      final container = testContainer(
        store: store,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
          googleSignInGatewayProvider.overrideWithValue(gateway),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.signOut();

      // Then
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
      expect(await store.read(), isNull);
    },
  );

  // Google's own sign-out is best-effort: when it throws, the session here
  // still ends and the stored token still goes.
  test(
    'GivenAThrowingGoogleSignOut_WhenSignedOut_ThenTheSessionEnds',
    () async {
      // Given
      when(() => repository.signOutFromGoogle())
          .thenAnswer((_) async => const Success<void>(null));
      final gateway = _FakeGoogleSignInGateway(
        signOutError: StateError('offline'),
      );
      final container = await googleSession(gateway);

      // When
      await container.read(sessionControllerProvider.notifier).signOut();

      // Then
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
      expect(await store.read(), isNull);
    },
  );

  // An API sign-out that fails with something other than a transport error —
  // an answer the client cannot read — is best-effort too, and Google is still
  // told.
  test('GivenAThrowingApiSignOut_WhenSignedOut_ThenTheSessionEnds', () async {
    // Given
    when(() => repository.signOutFromGoogle())
        .thenThrow(const FormatException('not an envelope'));
    final gateway = _FakeGoogleSignInGateway();
    final container = await googleSession(gateway);

    // When
    await container.read(sessionControllerProvider.notifier).signOut();

    // Then
    expect(gateway.signOuts, 1);
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    expect(await store.read(), isNull);
  });

  // A Google sign-out that never answers cannot hold the session open: it is
  // given a few seconds, and the session ends regardless.
  testWidgets('GivenAHangingGoogleSignOut_WhenSignedOut_ThenTheSessionEnds', (
    tester,
  ) async {
    // Given
    when(() => repository.signOutFromGoogle())
        .thenAnswer((_) async => const Success<void>(null));
    final gateway = _FakeGoogleSignInGateway(signOutHangs: true);
    final container = await googleSession(gateway);

    // When
    unawaited(container.read(sessionControllerProvider.notifier).signOut());
    await tester.pump(const Duration(seconds: 6));

    // Then
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    expect(await store.read(), isNull);
  });

  // The same for the API's half of a Google sign-out.
  testWidgets('GivenAHangingApiSignOut_WhenSignedOut_ThenTheSessionEnds', (
    tester,
  ) async {
    // Given
    when(() => repository.signOutFromGoogle())
        .thenAnswer((_) => Completer<Result<void>>().future);
    final gateway = _FakeGoogleSignInGateway();
    final container = await googleSession(gateway);

    // When
    unawaited(container.read(sessionControllerProvider.notifier).signOut());
    await tester.pump(const Duration(seconds: 6));

    // Then
    expect(gateway.signOuts, 1);
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    expect(await store.read(), isNull);
  });

  // An exchange whose answer the client cannot read is reported as such, not
  // thrown at the control that asked.
  test(
    'GivenAnUnreadableExchange_WhenExchanged_ThenAFailureIsReturned',
    () async {
      // Given
      when(
        () => repository.signInWithGoogle(
          idToken: 'id-token',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenThrow(const FormatException('not an envelope'));
      final container = testContainer(
        store: store,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
          googleSignInGatewayProvider.overrideWithValue(
            _FakeGoogleSignInGateway(),
          ),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      final result = await controller.exchangeGoogleIdToken('id-token');

      // Then
      expect(
        result.failureOrNull?.displayMessage,
        'The API returned an unexpected response.',
      );
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    },
  );

  // AF-06b — a refused exchange is reported as the refusal, even when telling
  // Google about it throws, so the control that asked stops waiting.
  test(
    'GivenARefusedExchange_WhenGoogleSignOutThrows_ThenTheRefusalIsReturned',
    () async {
      // Given
      const refusal = Failure(
        kind: FailureKind.forbidden,
        errors: <String>['Google Sign-In is not enabled for this scope.'],
      );
      when(
        () => repository.signInWithGoogle(
          idToken: 'id-token',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer((_) async => const FailureResult<AuthToken>(refusal));
      final gateway = _FakeGoogleSignInGateway(
        signOutError: StateError('offline'),
      );
      final container = testContainer(
        store: store,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
          googleSignInGatewayProvider.overrideWithValue(gateway),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      final result = await controller.exchangeGoogleIdToken('id-token');

      // Then
      expect(result.failureOrNull, refusal);
      expect(gateway.signOuts, 1);
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    },
  );

  // AF-05e — the API reports this with the token, so that is where the
  // principal reads it from. The JWT says nothing about it.
  test('GivenAnUnverifiedToken_WhenPrincipalRead_ThenEmailIsUnverified', () {
    // Given
    final token = AuthToken(
      value: _systemAdminJwt,
      expiresAt: DateTime.utc(2030),
      emailVerified: false,
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.emailVerified, isFalse);
  });

  test('GivenAVerifiedToken_WhenPrincipalRead_ThenEmailIsVerified', () {
    // Given
    final token = AuthToken(
      value: _systemAdminJwt,
      expiresAt: DateTime.utc(2030),
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.emailVerified, isTrue);
  });

  // AF-05e — verifying in this session does not get a new token from the API,
  // so the session's own answer is corrected rather than left stale.
  test(
    'GivenAnUnverifiedSession_WhenMarkedVerified_ThenThePromptEnds',
    () async {
      // Given
      await store.write(
        AuthToken(
          value: _systemAdminJwt,
          expiresAt: DateTime.utc(2030),
          emailVerified: false,
        ),
      );
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.markEmailVerified();

      // Then
      final state = container.read(sessionControllerProvider);
      expect((state as Authenticated).principal.emailVerified, isTrue);
    },
  );

  // And it survives a restart, or the prompt would return on the next launch.
  test('GivenAnUnverifiedSession_WhenMarkedVerified_ThenItIsStored', () async {
    // Given
    await store.write(
      AuthToken(
        value: _systemAdminJwt,
        expiresAt: DateTime.utc(2030),
        emailVerified: false,
      ),
    );
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.markEmailVerified();

    // Then
    expect((await store.read())?.emailVerified, isTrue);
  });

  // A sign-out that finishes while the verified token is being stored is not
  // undone by the write landing afterwards.
  test(
    'GivenASignOutDuringTheWrite_WhenMarkedVerified_ThenItStaysSignedOut',
    () async {
      // Given
      final held = _HeldWriteTokenStore();
      await held.write(
        AuthToken(
          value: _systemAdminJwt,
          expiresAt: DateTime.utc(2030),
          emailVerified: false,
        ),
      );
      final container = testContainer(
        store: held,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();
      final release = held.holdNextWrite();
      final marking = controller.markEmailVerified();

      // When
      await controller.signOut();
      release();
      await marking;

      // Then
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
      expect(await held.read(), isNull);
    },
  );

  test('GivenNoSession_WhenMarkedVerified_ThenNothingIsStored', () async {
    // Given
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.markEmailVerified();

    // Then
    expect(await store.read(), isNull);
  });

  // The API names the person `id` and writes the role as a string.
  test('GivenAnApiToken_WhenPrincipalRead_ThenIdAndRoleAreRead', () {
    // Given
    final token = AuthToken(
      value: testApiJwt(<String, Object?>{
        'id': '6f1d3a00-0000-0000-0000-000000000003',
        'role': '3',
        'scopeId': '6f1d3a00-0000-0000-0000-0000000000aa',
      }),
      expiresAt: DateTime.utc(2030),
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.id, '6f1d3a00-0000-0000-0000-000000000003');
    expect(principal.role, Role.user);
    expect(principal.scopeId, '6f1d3a00-0000-0000-0000-0000000000aa');
  });

  // A Scope Admin's owned scopes travel as one comma-separated string.
  test('GivenAScopeAdminToken_WhenPrincipalRead_ThenOwnedScopesAreSplit', () {
    // Given
    final token = AuthToken(
      value: testApiJwt(<String, Object?>{
        'id': '6f1d3a00-0000-0000-0000-000000000002',
        'role': '2',
        'ownedScopeIds': 'scope-a,scope-b',
      }),
      expiresAt: DateTime.utc(2030),
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.role, Role.scopeAdmin);
    expect(principal.ownedScopeIds, <String>['scope-a', 'scope-b']);
  });

  test('GivenAStoredScopeAdminToken_WhenRestored_ThenTheSessionIsUp', () async {
    // Given
    await store.write(
      AuthToken(
        value: testApiJwt(<String, Object?>{
          'id': '6f1d3a00-0000-0000-0000-000000000002',
          'role': '2',
          'ownedScopeIds': 'scope-a,scope-b',
        }),
        expiresAt: DateTime.utc(2030),
      ),
    );
    final container = containerWith();

    // When
    await container.read(sessionControllerProvider.notifier).restore();

    // Then
    final state = container.read(sessionControllerProvider);
    expect((state as Authenticated).principal.isScopeAdmin, isTrue);
  });

  // AF-07c must end: a store that cannot be read is no session, not a wait.
  test('GivenAnUnreadableStore_WhenRestored_ThenTheSessionSettles', () async {
    // Given
    final container = testContainer(
      store: _BrokenTokenStore(),
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(repository),
        scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
      ],
    );

    // When
    await container.read(sessionControllerProvider.notifier).restore();

    // Then
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
  });

  test(
    'GivenAnUnwritableStore_WhenSignedIn_ThenTheFailureIsReported',
    () async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => Success<LoginOutcome>(LoggedIn(tokenFor(_systemAdminJwt))),
      );
      final container = testContainer(
        store: _BrokenTokenStore(),
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      final result = await controller.signIn(
        email: 'a@b.c',
        password: 'secret',
      );

      // Then
      expect(result.isSuccess, isFalse);
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    },
  );

  // Signing out ends the session here even when the platform refuses to
  // delete the stored token.
  test(
    'GivenAnUnclearableStore_WhenSignedOut_ThenTheSessionStillEnds',
    () async {
      // Given
      final store = _ReadableBrokenTokenStore(
        AuthToken(value: _systemAdminJwt, expiresAt: DateTime.utc(2030)),
      );
      final container = testContainer(
        store: store,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.signOut();

      // Then
      expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    },
  );

  // UI-30 — the API marks a subject-rights-only token with a string claim.
  test('GivenASubjectRightsOnlyClaim_WhenPrincipalRead_ThenItIsRestricted', () {
    // Given
    final token = AuthToken(
      value: testApiJwt(<String, Object?>{
        'id': '6f1d3a00-0000-0000-0000-000000000003',
        'role': '1',
        'subjectRightsOnly': 'true',
      }),
      expiresAt: DateTime.utc(2030),
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.subjectRightsOnly, isTrue);
  });

  // FR-BI-12 — the API marks a customer account's holder with a string claim.
  test('GivenACustomerClaim_WhenDecoded_ThenIsCustomer', () {
    // Given
    final token = AuthToken(
      value: testApiJwt(<String, Object?>{
        'id': '6f1d3a00-0000-0000-0000-000000000003',
        'role': '2',
        'customerAccount': 'true',
      }),
      expiresAt: DateTime.utc(2030),
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.isCustomer, isTrue);
  });

  test('GivenNoCustomerClaim_WhenDecoded_ThenIsNoCustomer', () {
    // Given
    final token = AuthToken(
      value: testApiJwt(<String, Object?>{
        'id': '6f1d3a00-0000-0000-0000-000000000003',
        'role': '2',
      }),
      expiresAt: DateTime.utc(2030),
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.isCustomer, isFalse);
  });

  test('GivenAFullToken_WhenPrincipalRead_ThenItIsNotRestricted', () {
    // Given
    final token = AuthToken(
      value: testApiJwt(<String, Object?>{
        'id': '6f1d3a00-0000-0000-0000-000000000003',
        'role': '1',
      }),
      expiresAt: DateTime.utc(2030),
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.subjectRightsOnly, isFalse);
  });

  // UI-30 — what the sign-in response said is enough on its own, even for a
  // token whose payload cannot be read.
  test('GivenARestrictedResponseFlag_WhenPrincipalRead_ThenItIsRestricted', () {
    // Given
    final token = AuthToken(
      value: 'not-a-jwt',
      expiresAt: DateTime.utc(2030),
      processingRestricted: true,
    );

    // When
    final principal = principalFromToken(token);

    // Then
    expect(principal.subjectRightsOnly, isTrue);
  });

  // UI-30 main flow — AF-11i answers a password login with a restricted token.
  test(
    'GivenARestrictedPerson_WhenSignedIn_ThenTheSessionIsRestricted',
    () async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => Success<LoginOutcome>(
          LoggedIn(
            AuthToken(
              value: _systemAdminJwt,
              expiresAt: DateTime.utc(2030),
              processingRestricted: true,
            ),
          ),
        ),
      );
      final container = containerWith();

      // When
      await container
          .read(sessionControllerProvider.notifier)
          .signIn(email: 'a@b.c', password: 'secret');

      // Then
      final state = container.read(sessionControllerProvider);
      expect((state as Authenticated).principal.subjectRightsOnly, isTrue);
    },
  );

  // UI-30 — a restricted person with two-factor authentication passes the
  // challenge first, and UC-38 then issues the restricted token.
  test(
    'GivenARestrictedPersonWithTwoFactor_WhenVerified_ThenItIsRestricted',
    () async {
      // Given
      final container = await challengedContainer();
      when(
        () => repository.verifySecondFactor(
          challengeToken: 'challenge',
          code: '123456',
          isRecoveryCode: false,
        ),
      ).thenAnswer(
        (_) async => Success<AuthToken>(
          AuthToken(
            value: _systemAdminJwt,
            expiresAt: DateTime.utc(2030),
            processingRestricted: true,
          ),
        ),
      );

      // When
      await container
          .read(sessionControllerProvider.notifier)
          .submitSecondFactor('123456');

      // Then
      final state = container.read(sessionControllerProvider);
      expect((state as Authenticated).principal.subjectRightsOnly, isTrue);
    },
  );

  // UI-30 AF-30a — a session restored from storage is read from its claim.
  test('GivenAStoredRestrictedToken_WhenRestored_ThenItIsRestricted', () async {
    // Given
    await store.write(
      AuthToken(
        value: testApiJwt(<String, Object?>{
          'id': '6f1d3a00-0000-0000-0000-000000000003',
          'role': '3',
          'subjectRightsOnly': 'true',
        }),
        expiresAt: DateTime.utc(2030),
      ),
    );
    final container = containerWith();

    // When
    await container.read(sessionControllerProvider.notifier).restore();

    // Then
    final state = container.read(sessionControllerProvider);
    expect((state as Authenticated).principal.subjectRightsOnly, isTrue);
  });

  // UI-30 — the sign-in screen says why the person is back there.
  test('GivenALiftedRestriction_WhenSignedOut_ThenTheReasonIsKept', () async {
    // Given
    await store.write(tokenFor(_systemAdminJwt));
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.signOut(restrictionLifted: true);

    // Then
    final state = container.read(sessionControllerProvider);
    expect((state as Unauthenticated).restrictionLifted, isTrue);
    expect(state.sessionExpired, isFalse);
  });

  // UI-08, UI-09 — a change to the person's own sign-in details revokes the
  // token that made it, and the sign-in screen says why they are there.
  test('GivenChangedSignInDetails_WhenSignedOut_ThenTheReasonIsKept', () async {
    // Given
    await store.write(tokenFor(_systemAdminJwt));
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.signOut(credentialsChanged: true);

    // Then
    final state = container.read(sessionControllerProvider);
    expect((state as Unauthenticated).credentialsChanged, isTrue);
    expect(state.sessionExpired, isFalse);
    expect(await store.read(), isNull);
  });

  // UI-33 — the sign-in screen says signing in again opens the restricted
  // session.
  test(
    'GivenARestrictionJustImposed_WhenSignedOut_ThenTheReasonIsKept',
    () async {
      // Given
      await store.write(tokenFor(_systemAdminJwt));
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.signOut(processingRestricted: true);

      // Then
      final state = container.read(sessionControllerProvider);
      expect((state as Unauthenticated).processingRestricted, isTrue);
      expect(state.restrictionLifted, isFalse);
      expect(state.sessionExpired, isFalse);
      expect(await store.read(), isNull);
    },
  );

  // UI-33 — once restricted, the API refuses the full token everywhere but
  // the rights endpoints, its Google sign-out included; Google still is told.
  test(
    'GivenAGoogleSessionJustRestricted_WhenSignedOut_ThenTheApiIsNotCalled',
    () async {
      // Given
      final gateway = _FakeGoogleSignInGateway();
      await store.write(
        AuthToken(
          value: _systemAdminJwt,
          expiresAt: DateTime.utc(2030),
          viaGoogle: true,
        ),
      );
      final container = testContainer(
        store: store,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          googleSignInGatewayProvider.overrideWithValue(gateway),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.signOut(processingRestricted: true);

      // Then
      verifyNever(() => repository.signOutFromGoogle());
      expect(gateway.signOuts, 1);
    },
  );

  // UI-30 — the API's Google sign-out is not one of the four endpoints a
  // restricted token is admitted to, so it is not asked; Google still is.
  test(
    'GivenARestrictedGoogleSession_WhenSignedOut_ThenTheApiIsNotCalled',
    () async {
      // Given
      final gateway = _FakeGoogleSignInGateway();
      await store.write(
        AuthToken(
          value: _systemAdminJwt,
          expiresAt: DateTime.utc(2030),
          viaGoogle: true,
          processingRestricted: true,
        ),
      );
      final container = testContainer(
        store: store,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
          googleSignInGatewayProvider.overrideWithValue(gateway),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.signOut();

      // Then
      verifyNever(() => repository.signOutFromGoogle());
      expect(gateway.signOuts, 1);
    },
  );

  // UC-46 — the session holds the token, so the screen never handles it.
  test('GivenAChallenge_WhenACodeIsResent_ThenTheHeldTokenIsUsed', () async {
    // Given
    final container = await challengedContainer(
      methods: const <String>['Email'],
    );
    when(() => repository.resendSecondFactorCode(challengeToken: 'challenge'))
        .thenAnswer((_) async => const Success<void>(null));

    // When
    final result = await container
        .read(sessionControllerProvider.notifier)
        .resendSecondFactorCode();

    // Then
    expect(result.isSuccess, isTrue);
    verify(() => repository.resendSecondFactorCode(challengeToken: 'challenge'))
        .called(1);
  });

  // UI-43 — a sign-up by invitation ends on the sign-in screen, which says
  // the account is ready.
  test(
    'GivenNoSession_WhenAnAccountIsCreated_ThenTheSignInScreenIsTold',
    () async {
      // Given
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      controller.noteAccountCreated();

      // Then
      final state = container.read(sessionControllerProvider);
      expect((state as Unauthenticated).accountCreated, isTrue);
      expect(state.sessionExpired, isFalse);
    },
  );

  // A session already up is not ended by a sign-up finishing elsewhere.
  test('GivenASession_WhenAnAccountIsCreated_ThenTheSessionStays', () async {
    // Given
    await store.write(tokenFor(_systemAdminJwt));
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    controller.noteAccountCreated();

    // Then
    expect(container.read(sessionControllerProvider), isA<Authenticated>());
  });

  test(
    'GivenADeliberateSignOut_WhenSignedOut_ThenNoAccountIsCalledNew',
    () async {
      // Given
      await store.write(tokenFor(_systemAdminJwt));
      final container = containerWith();
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.signOut();

      // Then
      final state = container.read(sessionControllerProvider);
      expect((state as Unauthenticated).accountCreated, isFalse);
    },
  );

  // FR-RG-15 — the code typed on `/sign-up` goes with Google's ID token, so
  // the first exchange can create the Google User by invitation.
  test(
    'GivenAnInvitationCode_WhenAGoogleTokenIsExchanged_ThenTheCodeIsSent',
    () async {
      // Given
      when(
        () => repository.signInWithGoogle(
          idToken: any(named: 'idToken'),
          scopeId: any(named: 'scopeId'),
          invitationCode: any(named: 'invitationCode'),
        ),
      ).thenAnswer((_) async => Success<AuthToken>(tokenFor(_systemAdminJwt)));
      final container = testContainer(
        store: store,
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(
            const FixedScopeSource('scope-public-id'),
          ),
          googleSignInGatewayProvider.overrideWithValue(
            _FakeGoogleSignInGateway(),
          ),
        ],
      );
      final controller = container.read(sessionControllerProvider.notifier);
      await controller.restore();

      // When
      await controller.exchangeGoogleIdToken(
        'id-token',
        invitationCode: 'ABCD-EFGH-JKMN-PQRS',
      );

      // Then
      verify(
        () => repository.signInWithGoogle(
          idToken: 'id-token',
          scopeId: 'scope-public-id',
          invitationCode: 'ABCD-EFGH-JKMN-PQRS',
        ),
      ).called(1);
    },
  );

  test('GivenAnInvitationCode_WhenGoogleIsRunHere_ThenTheCodeIsSent', () async {
    // Given
    when(
      () => repository.signInWithGoogle(
        idToken: any(named: 'idToken'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) async => Success<AuthToken>(tokenFor(_systemAdminJwt)));
    final container = testContainer(
      store: store,
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(repository),
        scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
        googleSignInGatewayProvider.overrideWithValue(
          _FakeGoogleSignInGateway(
            attempt: const GoogleIdTokenObtained('id-token'),
          ),
        ),
      ],
    );
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    await controller.signInWithGoogle(invitationCode: 'abcd efgh');

    // Then
    verify(
      () => repository.signInWithGoogle(
        idToken: 'id-token',
        invitationCode: 'abcd efgh',
      ),
    ).called(1);
  });

  test('GivenNoChallenge_WhenACodeIsResent_ThenNothingIsSent', () async {
    // Given
    final container = containerWith();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();

    // When
    final result = await controller.resendSecondFactorCode();

    // Then
    expect(result.isSuccess, isFalse);
    expect(result.failureOrNull?.errors, <String>[
      'There is no sign-in to send a code for.',
    ]);
    verifyNever(
      () => repository.resendSecondFactorCode(
        challengeToken: any(named: 'challengeToken'),
      ),
    );
  });
  // AF-43h — an invitation link's code is for a visitor with no account.
  // Whoever holds a session is sent away from both sign-up pages before
  // either can take the code, so it goes when the session begins; a later
  // visit after signing out must not be prefilled with it.
  ProviderContainer containerWithEntryCode() => testContainer(
    store: store,
    overrides: <Override>[
      authRepositoryProvider.overrideWithValue(repository),
      scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
      entryLinkProvider.overrideWith(
        () => EntryLinkController(
          const EntryLink(
            resetToken: 'reset-token',
            invitationCode: 'ABCD-EFGH-JKMN-PQRS',
          ),
        ),
      ),
    ],
  );

  test(
    'GivenAnEntryCode_WhenASessionIsRestored_ThenTheCodeIsForgotten',
    () async {
      // Given
      await store.write(tokenFor(_systemAdminJwt));
      final container = containerWithEntryCode();
      container.read(entryLinkProvider);

      // When
      await container.read(sessionControllerProvider.notifier).restore();

      // Then
      expect(container.read(sessionControllerProvider), isA<Authenticated>());
      expect(container.read(entryLinkProvider).invitationCode, isNull);
      expect(container.read(entryLinkProvider).resetToken, 'reset-token');
    },
  );

  test('GivenAnEntryCode_WhenSignedIn_ThenTheCodeIsForgotten', () async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => Success<LoginOutcome>(LoggedIn(tokenFor(_systemAdminJwt))),
    );
    final container = containerWithEntryCode();
    final controller = container.read(sessionControllerProvider.notifier);
    await controller.restore();
    expect(
      container.read(entryLinkProvider).invitationCode,
      'ABCD-EFGH-JKMN-PQRS',
    );

    // When
    await controller.signIn(email: 'a@b.c', password: 'secret');

    // Then
    expect(container.read(entryLinkProvider).invitationCode, isNull);
  });

  test('GivenAnEntryCode_WhenNoSessionIsRestored_ThenTheCodeIsKept', () async {
    // Given
    final container = containerWithEntryCode();

    // When
    await container.read(sessionControllerProvider.notifier).restore();

    // Then
    expect(container.read(sessionControllerProvider), isA<Unauthenticated>());
    expect(
      container.read(entryLinkProvider).invitationCode,
      'ABCD-EFGH-JKMN-PQRS',
    );
  });
}

/// Reads a token but refuses to delete it.
class _ReadableBrokenTokenStore implements TokenStore {
  _ReadableBrokenTokenStore(this._token);

  final AuthToken _token;

  @override
  Future<AuthToken?> read() async => _token;

  @override
  Future<void> write(AuthToken token) async {}

  @override
  Future<void> clear() async => throw StateError('keyring locked');
}

/// An in-memory store whose next write can be held until released, so a test
/// can finish something else while it is under way.
class _HeldWriteTokenStore implements TokenStore {
  AuthToken? _token;
  Completer<void>? _hold;

  /// Holds the next write; the returned callback lets it complete.
  void Function() holdNextWrite() {
    final hold = Completer<void>();
    _hold = hold;

    return hold.complete;
  }

  @override
  Future<AuthToken?> read() async => _token;

  @override
  Future<void> write(AuthToken token) async {
    final hold = _hold;
    _hold = null;

    if (hold != null) {
      await hold.future;
    }

    _token = token;
  }

  @override
  Future<void> clear() async => _token = null;
}
