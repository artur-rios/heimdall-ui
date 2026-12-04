import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_api_client/api.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/auth/data/auth_repository_impl.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/two_factor.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';

import '../../../support/stub_adapter.dart';

void main() {
  late Dio dio;
  late ApiAuthRepository repository;
  late StubAdapter adapter;

  ApiAuthRepository repositoryAnswering(StubAnswer answer) {
    adapter = StubAdapter(answer);
    dio.httpClientAdapter = adapter;

    return ApiAuthRepository(AuthClient(dio));
  }

  /// A verify response carrying a usable token.
  const acceptedChallenge = StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{
        'token': 'jwt',
        'expiresAt': '2030-01-01T00:00:00Z',
      },
    },
  );

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  });

  test('GivenTokenResponse_WhenLoggingIn_ThenLoggedInIsReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'token': 'jwt',
            'expiresAt': '2030-01-01T00:00:00Z',
            'requiresTwoFactor': false,
          },
        },
      ),
    );

    // When
    final result = await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect(result.valueOrNull, isA<LoggedIn>());
    expect((result.valueOrNull! as LoggedIn).token.value, 'jwt');
  });

  // The scope travels as it does for Google, so a User can be found.
  test('GivenAScope_WhenLoggingIn_ThenItTravelsInTheBody', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'token': 'jwt',
            'expiresAt': '2030-01-01T00:00:00Z',
            'requiresTwoFactor': false,
          },
        },
      ),
    );

    // When
    await repository.login(
      email: 'a@b.c',
      password: 'secret',
      scopeId: 'scope-public-id',
    );

    // Then
    expect(adapter.requests.single['email'], 'a@b.c');
    expect(adapter.requests.single['scopeId'], 'scope-public-id');
  });

  test('GivenNoScope_WhenLoggingIn_ThenTheBodyCarriesNone', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'token': 'jwt',
            'expiresAt': '2030-01-01T00:00:00Z',
            'requiresTwoFactor': false,
          },
        },
      ),
    );

    // When
    await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect(adapter.requests.single['scopeId'], isNull);
  });

  // AF-01c — the API answers with a challenge instead of a token.
  test(
    'GivenTwoFactorResponse_WhenLoggingIn_ThenTwoFactorRequiredIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': <String, dynamic>{
              'requiresTwoFactor': true,
              'challengeToken': 'challenge',
              'availableMethods': <String>['Totp', 'Email'],
            },
          },
        ),
      );

      // When
      final result = await repository.login(email: 'a@b.c', password: 'secret');

      // Then
      final outcome = result.valueOrNull;
      expect(outcome, isA<TwoFactorRequired>());
      expect((outcome! as TwoFactorRequired).challengeToken, 'challenge');
      expect((outcome as TwoFactorRequired).availableMethods, <String>[
        'Totp',
        'Email',
      ]);
    },
  );

  // AF-01a — an unsuccessful envelope carries the reason in `errors`.
  test(
    'GivenRejectedEnvelope_WhenLoggingIn_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['Invalid email or password.'],
            'data': null,
          },
        ),
      );

      // When
      final result = await repository.login(email: 'a@b.c', password: 'wrong');

      // Then
      expect(result.failureOrNull?.errors, <String>[
        'Invalid email or password.',
      ]);
    },
  );

  // AF-01a — the API answers 401 for every rejection, body and all.
  test(
    'GivenUnauthorizedStatus_WhenLoggingIn_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 401,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['Invalid credentials.'],
          },
        ),
      );

      // When
      final result = await repository.login(email: 'a@b.c', password: 'wrong');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unauthorized);
      expect(result.failureOrNull?.errors, <String>['Invalid credentials.']);
    },
  );

  // AF-01d — the API could not be reached at all.
  test(
    'GivenTransportFailure_WhenLoggingIn_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.login(email: 'a@b.c', password: 'secret');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  // A successful envelope that carries neither a token nor a challenge.
  test('GivenIncompleteEnvelope_WhenLoggingIn_ThenFailureIsReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{'requiresTwoFactor': false},
        },
      ),
    );

    // When
    final result = await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect(result.failureOrNull, isNotNull);
  });

  test('GivenTokenResponse_WhenVerifying_ThenTheTokenIsReturned', () async {
    // Given
    repository = repositoryAnswering(acceptedChallenge);

    // When
    final result = await repository.verifySecondFactor(
      challengeToken: 'challenge',
      code: '123456',
    );

    // Then
    expect(result.valueOrNull?.value, 'jwt');
  });

  test('GivenGeneratedCode_WhenVerifying_ThenItIsSentAsTheCode', () async {
    // Given
    repository = repositoryAnswering(acceptedChallenge);

    // When
    await repository.verifySecondFactor(
      challengeToken: 'challenge',
      code: '123456',
    );

    // Then
    expect(adapter.requests.single['code'], '123456');
  });

  // AF-02d — the API checks a recovery code against a different secret, so it
  // travels in its own field.
  test(
    'GivenRecoveryCode_WhenVerifying_ThenItIsSentAsTheRecoveryCode',
    () async {
      // Given
      repository = repositoryAnswering(acceptedChallenge);

      // When
      await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: 'recovery-code',
        isRecoveryCode: true,
      );

      // Then
      expect(adapter.requests.single['recoveryCode'], 'recovery-code');
    },
  );

  // AF-02a — an unsuccessful envelope carries the reason in `errors`.
  test(
    'GivenRejectedEnvelope_WhenVerifying_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['The code is incorrect.'],
            'data': null,
          },
        ),
      );

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '000000',
      );

      // Then
      expect(result.failureOrNull?.errors, <String>['The code is incorrect.']);
    },
  );

  // AF-02b — a challenge the API no longer recognises comes back as a 401.
  test(
    'GivenUnauthorizedStatus_WhenVerifying_ThenUnauthorizedFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 401,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['The challenge has expired.'],
          },
        ),
      );

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'stale',
        code: '123456',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unauthorized);
    },
  );

  test(
    'GivenTransportFailure_WhenVerifying_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '123456',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  test(
    'GivenAcceptedEnvelope_WhenRequestingRecovery_ThenSuccessIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': null,
          },
        ),
      );

      // When
      final result = await repository.requestPasswordRecovery(email: 'a@b.c');

      // Then
      expect(result.isSuccess, isTrue);
    },
  );

  test(
    'GivenAnAddress_WhenRequestingRecovery_ThenItIsSentAsTheEmail',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': null,
          },
        ),
      );

      // When
      await repository.requestPasswordRecovery(email: 'a@b.c');

      // Then
      expect(adapter.requests.single['email'], 'a@b.c');
    },
  );

  // The neutral confirmation: the API answers an unknown address the same way,
  // and nothing here reads any further into it.
  test(
    'GivenUnknownAddress_WhenRequestingRecovery_ThenSuccessIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': null,
          },
        ),
      );

      // When
      final result = await repository.requestPasswordRecovery(
        email: 'nobody@nowhere.invalid',
      );

      // Then
      expect(result.isSuccess, isTrue);
    },
  );

  test(
    'GivenRejectedEnvelope_WhenRequestingRecovery_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 400,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['Email is not in a valid format.'],
          },
        ),
      );

      // When
      final result = await repository.requestPasswordRecovery(email: 'nope');

      // Then
      expect(result.failureOrNull?.errors, <String>[
        'Email is not in a valid format.',
      ]);
    },
  );

  // AF-03b — the API could not be reached at all.
  test(
    'GivenTransportFailure_WhenRequestingRecovery_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.requestPasswordRecovery(email: 'a@b.c');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  test('GivenAcceptedEnvelope_WhenResetting_ThenSuccessIsReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': null,
        },
      ),
    );

    // When
    final result = await repository.resetPassword(
      token: 'reset-token',
      newPassword: 'new-secret',
    );

    // Then
    expect(result.isSuccess, isTrue);
  });

  test('GivenAResetToken_WhenResetting_ThenTokenAndPasswordAreSent', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': null,
        },
      ),
    );

    // When
    await repository.resetPassword(
      token: 'reset-token',
      newPassword: 'new-secret',
    );

    // Then
    expect(adapter.requests.single['token'], 'reset-token');
    expect(adapter.requests.single['newPassword'], 'new-secret');
  });

  // AF-04b — an unknown, expired, or spent token answers 400 by name.
  test('GivenRejectedToken_WhenResetting_ThenApiErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 400,
        body: <String, dynamic>{
          'success': false,
          'errors': <String>['The reset token has expired.'],
        },
      ),
    );

    // When
    final result = await repository.resetPassword(
      token: 'stale',
      newPassword: 'new-secret',
    );

    // Then
    expect(result.failureOrNull?.errors, <String>[
      'The reset token has expired.',
    ]);
  });

  // AF-04d — the envelope reports failure within a 200.
  test(
    'GivenRejectedPasswordEnvelope_WhenResetting_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['Password must be at least 8 characters.'],
            'data': null,
          },
        ),
      );

      // When
      final result = await repository.resetPassword(
        token: 'reset-token',
        newPassword: 'short',
      );

      // Then
      expect(result.failureOrNull?.errors, <String>[
        'Password must be at least 8 characters.',
      ]);
    },
  );

  test(
    'GivenTransportFailure_WhenResetting_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.resetPassword(
        token: 'reset-token',
        newPassword: 'new-secret',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  test('GivenAVerificationToken_WhenVerifying_ThenTheTokenIsSent', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'messages': <String>[],
          'errors': <String>[],
          'data': null,
        },
      ),
    );

    // When
    await repository.verifyEmail(token: 'verification-token');

    // Then
    expect(adapter.requests.single['token'], 'verification-token');
  });

  // AF-05d — an address already verified answers successfully, and only the
  // envelope's messages say which of the two happened.
  test('GivenAcceptedEnvelope_WhenVerifying_ThenMessagesAreReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'messages': <String>['This address was already verified.'],
          'errors': <String>[],
          'data': null,
        },
      ),
    );

    // When
    final result = await repository.verifyEmail(token: 'spent-token');

    // Then
    expect(result.valueOrNull, <String>['This address was already verified.']);
  });

  // AF-05b — an unknown, expired, or spent token answers 400 by name.
  test('GivenRejectedToken_WhenVerifying_ThenApiErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 400,
        body: <String, dynamic>{
          'success': false,
          'errors': <String>['The verification token has expired.'],
        },
      ),
    );

    // When
    final result = await repository.verifyEmail(token: 'stale');

    // Then
    expect(result.failureOrNull?.errors, <String>[
      'The verification token has expired.',
    ]);
  });

  test(
    'GivenTransportFailure_WhenVerifying_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.verifyEmail(token: 'verification-token');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  // AF-05c — the resend takes no body; the person comes from the token.
  test('GivenASession_WhenResending_ThenNoBodyIsSent', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': null,
        },
      ),
    );

    // When
    final result = await repository.resendVerificationEmail();

    // Then
    expect(result.isSuccess, isTrue);
    expect(adapter.requests, isEmpty);
  });

  test('GivenRejectedResend_WhenResending_ThenApiErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 400,
        body: <String, dynamic>{
          'success': false,
          'errors': <String>['This address is already verified.'],
        },
      ),
    );

    // When
    final result = await repository.resendVerificationEmail();

    // Then
    expect(result.failureOrNull?.errors, <String>[
      'This address is already verified.',
    ]);
  });

  test(
    'GivenTransportFailure_WhenResending_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.resendVerificationEmail();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  /// A Google exchange answering with a usable token.
  const acceptedGoogleExchange = StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{
        'token': 'jwt',
        'expiresAt': '2030-01-01T00:00:00Z',
      },
    },
  );

  test(
    'GivenAnIdToken_WhenSigningInWithGoogle_ThenTheTokenIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(acceptedGoogleExchange);

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
        scopeId: 'scope-public-id',
      );

      // Then
      expect(result.valueOrNull?.value, 'jwt');
    },
  );

  // The session must remember it came from Google, so sign-out can tell it.
  test(
    'GivenAnIdToken_WhenSigningInWithGoogle_ThenTheTokenIsMarkedGoogle',
    () async {
      // Given
      repository = repositoryAnswering(acceptedGoogleExchange);

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
        scopeId: 'scope-public-id',
      );

      // Then
      expect(result.valueOrNull?.viaGoogle, isTrue);
    },
  );

  test('GivenAScope_WhenSigningInWithGoogle_ThenBothTravelInTheBody', () async {
    // Given
    repository = repositoryAnswering(acceptedGoogleExchange);

    // When
    await repository.signInWithGoogle(
      idToken: 'google-id-token',
      scopeId: 'scope-public-id',
    );

    // Then
    expect(adapter.requests.single['idToken'], 'google-id-token');
    expect(adapter.requests.single['scopeId'], 'scope-public-id');
  });

  // AF-06b — the scope has Google Sign-In switched off, which the API answers
  // 403 for a missing, deleted, and disabled scope alike.
  test(
    'GivenDisabledScope_WhenSigningInWithGoogle_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 403,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['Google Sign-In is not enabled for this scope.'],
          },
        ),
      );

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
        scopeId: 'scope-public-id',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.forbidden);
      expect(result.failureOrNull?.errors, <String>[
        'Google Sign-In is not enabled for this scope.',
      ]);
    },
  );

  // AF-06d — the API refuses the ID token, answering 401 as login does.
  test(
    'GivenRejectedIdToken_WhenSigningInWithGoogle_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 401,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['That Google account could not be signed in.'],
          },
        ),
      );

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'forged',
        scopeId: 'scope-public-id',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unauthorized);
    },
  );

  test('GivenTransportFailure_WhenSigningInWithGoogle_ThenNetworkFailureIsReturned', () async {
    // Given
    repository = repositoryAnswering(const StubAnswer(status: 0));

    // When
    final result = await repository.signInWithGoogle(
      idToken: 'google-id-token',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.network);
  });

  // The sign-out takes no body: the Google User comes from the bearer token.
  test('GivenAGoogleSession_WhenSigningOut_ThenNoBodyIsSent', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': null,
        },
      ),
    );

    // When
    final result = await repository.signOutFromGoogle();

    // Then
    expect(result.isSuccess, isTrue);
    expect(adapter.requests, isEmpty);
  });

  // AF-05e — the API reports the address's state with every token it issues,
  // on all three of the endpoints that issue one.
  test('GivenAnUnverifiedAddress_WhenLoggingIn_ThenTheTokenSaysSo', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'token': 'jwt',
            'expiresAt': '2030-01-01T00:00:00Z',
            'requiresTwoFactor': false,
            'emailVerified': false,
          },
        },
      ),
    );

    // When
    final result = await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect((result.valueOrNull! as LoggedIn).token.emailVerified, isFalse);
  });

  test(
    'GivenAnUnverifiedAddress_WhenVerifyingTheFactor_ThenTheTokenSaysSo',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': <String, dynamic>{
              'token': 'jwt',
              'expiresAt': '2030-01-01T00:00:00Z',
              'emailVerified': false,
            },
          },
        ),
      );

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '123456',
      );

      // Then
      expect(result.valueOrNull?.emailVerified, isFalse);
    },
  );

  test(
    'GivenAnUnverifiedAddress_WhenSigningInWithGoogle_ThenTheTokenSaysSo',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': <String, dynamic>{
              'token': 'jwt',
              'expiresAt': '2030-01-01T00:00:00Z',
              'emailVerified': false,
            },
          },
        ),
      );

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
      );

      // Then
      expect(result.valueOrNull?.emailVerified, isFalse);
    },
  );

  // A response that omits it is not saying the address is unverified.
  test('GivenNoAnswerAboutTheAddress_WhenLoggingIn_ThenItIsVerified', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'token': 'jwt',
            'expiresAt': '2030-01-01T00:00:00Z',
            'requiresTwoFactor': false,
          },
        },
      ),
    );

    // When
    final result = await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect((result.valueOrNull! as LoggedIn).token.emailVerified, isTrue);
  });

  test(
    'GivenRejectedSignOut_WhenSigningOut_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 401,
          body: <String, dynamic>{
            'success': false,
            'errors': <String>['Not a Google session.'],
          },
        ),
      );

      // When
      final result = await repository.signOutFromGoogle();

      // Then
      expect(result.failureOrNull?.errors, <String>['Not a Google session.']);
    },
  );

  test('GivenAConfiguration_WhenStatusRead_ThenTheFlagsAreReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'isActive': true,
            'appEnabled': true,
            'emailEnabled': false,
            'remainingRecoveryCodes': 7,
          },
        },
      ),
    );

    // When
    final result = await repository.twoFactorStatus();

    // Then
    expect(result.valueOrNull?.isActive, isTrue);
    expect(result.valueOrNull?.methods, <TwoFactorMethod>[TwoFactorMethod.app]);
    expect(result.valueOrNull?.remainingRecoveryCodes, 7);
  });

  // A Google User is refused permanently, which the screen says rather than
  // offering a retry — so the kind has to survive.
  test('GivenAGoogleUser_WhenStatusRead_ThenForbiddenIsReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 403,
        body: <String, dynamic>{'success': false, 'errors': <String>[]},
      ),
    );

    // When
    final result = await repository.twoFactorStatus();

    // Then
    expect(result.failureOrNull?.kind, FailureKind.forbidden);
  });

  test('GivenTheAppMethod_WhenEnabled_ThenItsWireValueIsSent', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{'otpAuthUri': 'otpauth://totp/x?secret=A'},
        },
      ),
    );

    // When
    await repository.enableTwoFactor(
      TwoFactorMethod.app,
      currentPassword: 'secret',
    );

    // Then
    expect(adapter.requests.single['methods'], <String>['App']);
  });

  // FR-AU-17 — starting a setup asks for the current password.
  test('GivenAPassword_WhenEnabled_ThenItIsSent', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{'otpAuthUri': 'otpauth://totp/x?secret=A'},
        },
      ),
    );

    // When
    await repository.enableTwoFactor(
      TwoFactorMethod.app,
      currentPassword: 'secret',
    );

    // Then
    expect(adapter.requests.single['currentPassword'], 'secret');
  });

  test('GivenTheAppMethod_WhenEnabled_ThenTheUriIsReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'otpAuthUri': 'otpauth://totp/x?secret=JBSWY3DPEHPK3PXP',
          },
        },
      ),
    );

    // When
    final result = await repository.enableTwoFactor(
      TwoFactorMethod.app,
      currentPassword: 'secret',
    );

    // Then
    expect(result.valueOrNull?.secret, 'JBSWY3DPEHPK3PXP');
  });

  test('GivenTheEmailMethod_WhenEnabled_ThenTheCodeSentFlagIsRead', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{'emailCodeSent': true},
        },
      ),
    );

    // When
    final result = await repository.enableTwoFactor(
      TwoFactorMethod.email,
      currentPassword: 'secret',
    );

    // Then
    expect(result.valueOrNull?.emailCodeSent, isTrue);
    expect(result.valueOrNull?.otpAuthUri, isNull);
  });

  // The command takes the two methods in separate fields; the wrong one would
  // have the API check the code against the wrong secret.
  test('GivenAnAppCode_WhenConfirmed_ThenItTravelsAsTheAppCode', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'enabled': true,
            'recoveryCodes': <String>['aaa', 'bbb'],
          },
        },
      ),
    );

    // When
    await repository.confirmTwoFactor(
      method: TwoFactorMethod.app,
      code: '123456',
    );

    // Then
    expect(adapter.requests.single['appCode'], '123456');
    expect(adapter.requests.single['emailCode'], isNull);
  });

  test('GivenAnEmailCode_WhenConfirmed_ThenItTravelsAsTheEmailCode', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'enabled': true,
            'recoveryCodes': <String>['aaa'],
          },
        },
      ),
    );

    // When
    await repository.confirmTwoFactor(
      method: TwoFactorMethod.email,
      code: '654321',
    );

    // Then
    expect(adapter.requests.single['emailCode'], '654321');
    expect(adapter.requests.single['appCode'], isNull);
  });

  test('GivenAConfirmedSetup_WhenConfirmed_ThenTheCodesAreReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'enabled': true,
            'recoveryCodes': <String>['aaa', 'bbb', 'ccc'],
          },
        },
      ),
    );

    // When
    final result = await repository.confirmTwoFactor(
      method: TwoFactorMethod.app,
      code: '123456',
    );

    // Then
    expect(result.valueOrNull, <String>['aaa', 'bbb', 'ccc']);
  });

  // AF-09a — the code was wrong, and the API's own words say so.
  test('GivenAWrongCode_WhenConfirmed_ThenApiErrorsAreReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': false,
          'errors': <String>['That code is not correct.'],
        },
      ),
    );

    // When
    final result = await repository.confirmTwoFactor(
      method: TwoFactorMethod.app,
      code: '000000',
    );

    // Then
    expect(result.failureOrNull?.errors, <String>['That code is not correct.']);
  });

  test('GivenAPassword_WhenDisabled_ThenOnlyThatFieldIsFilled', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{'disabled': true},
        },
      ),
    );

    // When
    await repository.disableTwoFactor(password: 'secret');

    // Then
    expect(adapter.requests.single['password'], 'secret');
    expect(adapter.requests.single['code'], isNull);
    expect(adapter.requests.single['recoveryCode'], isNull);
  });

  // AF-09d — the API rejected the credential, and the feature stays on.
  test('GivenABadCredential_WhenDisabled_ThenApiErrorsAreReturned', () async {
    // Given
    final repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': false,
          'errors': <String>['That password is not correct.'],
        },
      ),
    );

    // When
    final result = await repository.disableTwoFactor(password: 'wrong');

    // Then
    expect(result.failureOrNull?.errors, <String>[
      'That password is not correct.',
    ]);
  });

  test(
    'GivenARecoveryCode_WhenRegenerated_ThenTheNewCodesAreReturned',
    () async {
      // Given
      final repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': <String, dynamic>{
              'recoveryCodes': <String>['xxx', 'yyy'],
            },
          },
        ),
      );

      // When
      final result = await repository.regenerateRecoveryCodes(
        recoveryCode: 'old-one',
      );

      // Then
      expect(result.valueOrNull, <String>['xxx', 'yyy']);
      expect(adapter.requests.single['recoveryCode'], 'old-one');
    },
  );

  test(
    'GivenNoConnection_WhenStatusRead_ThenNetworkFailureIsReturned',
    () async {
      // Given
      final repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.twoFactorStatus();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  /// A token response carrying the restricted flag, as AF-11i, AF-25e and
  /// UC-38 answer for a person whose processing is restricted.
  const restrictedToken = StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{
        'token': 'jwt',
        'expiresAt': '2030-01-01T00:00:00Z',
        'requiresTwoFactor': false,
        'processingRestricted': true,
      },
    },
  );

  // What the second factor and Google sign-in answer: a token, never the
  // login's requiresTwoFactor.
  const restrictedSession = StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{
        'token': 'jwt',
        'expiresAt': '2030-01-01T00:00:00Z',
        'processingRestricted': true,
      },
    },
  );

  // UI-30 — AF-11i.
  test('GivenARestrictedPerson_WhenLoggingIn_ThenTheTokenSaysSo', () async {
    // Given
    repository = repositoryAnswering(restrictedToken);

    // When
    final result = await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect(
      (result.valueOrNull! as LoggedIn).token.processingRestricted,
      isTrue,
    );
  });

  test('GivenAnUnflaggedResponse_WhenLoggingIn_ThenTheTokenIsFull', () async {
    // Given
    repository = repositoryAnswering(acceptedChallenge);

    // When
    final result = await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect(
      (result.valueOrNull! as LoggedIn).token.processingRestricted,
      isFalse,
    );
  });

  // UI-30 — UC-38 ends the same way for a restricted person.
  test(
    'GivenARestrictedPerson_WhenVerifyingTheChallenge_ThenTheTokenSaysSo',
    () async {
      // Given
      repository = repositoryAnswering(restrictedSession);

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '123456',
      );

      // Then
      expect(result.valueOrNull?.processingRestricted, isTrue);
    },
  );

  // UI-30 — AF-25e.
  test(
    'GivenARestrictedGoogleUser_WhenSigningInWithGoogle_ThenTheTokenSaysSo',
    () async {
      // Given
      repository = repositoryAnswering(restrictedSession);

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
        scopeId: 'scope-public-id',
      );

      // Then
      expect(result.valueOrNull?.processingRestricted, isTrue);
    },
  );

  // UC-46 — the held challenge token is what asks for a new code.
  test('GivenAChallenge_WhenACodeIsResent_ThenTheTokenTravels', () async {
    // Given
    repository = repositoryAnswering(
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
    final result = await repository.resendSecondFactorCode(
      challengeToken: 'challenge',
    );

    // Then
    expect(result.isSuccess, isTrue);
    expect(adapter.requests.single, <String, dynamic>{
      'challengeToken': 'challenge',
    });
  });

  test(
    'GivenNoConnection_WhenACodeIsResent_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(const StubAnswer(status: 0));

      // When
      final result = await repository.resendSecondFactorCode(
        challengeToken: 'challenge',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  /// A refusal inside a 2xx, which the API answers often enough that the
  /// envelope, not the status, is what is read.
  const refusedInEnvelope = StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': false,
      'errors': <String>['Refused by the API.'],
    },
  );

  /// A refusal that gives no reason at all.
  const refusedWithoutReason = StubAnswer(
    status: 200,
    body: <String, dynamic>{'success': false},
  );

  /// A successful envelope that carries no data.
  const acceptedWithoutData = StubAnswer(
    status: 200,
    body: <String, dynamic>{'success': true, 'errors': <String>[]},
  );

  /// A token without the expiry that has to come with it.
  const tokenWithoutExpiry = StubAnswer(
    status: 200,
    body: <String, dynamic>{
      'success': true,
      'errors': <String>[],
      'data': <String, dynamic>{'token': 'jwt'},
    },
  );

  /// The API's one refusal of a mistyped password or code under a token.
  const wrongCredential = StubAnswer(
    status: 401,
    body: <String, dynamic>{
      'success': false,
      'errors': <String>['The password or code is incorrect.'],
    },
  );

  const noConnection = StubAnswer(status: 0);

  const incompleteResponse = <String>[
    'The API returned an incomplete response.',
  ];

  test('GivenACredential_WhenLoggingIn_ThenItIsPostedToTheLogin', () async {
    // Given
    repository = repositoryAnswering(acceptedChallenge);

    // When
    await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    expect(adapter.methods.single, 'POST');
    expect(adapter.paths.single, '/api/auth/login');
    expect(adapter.requests.single['password'], 'secret');
  });

  test('GivenATokenResponse_WhenLoggingIn_ThenItsExpiryIsMapped', () async {
    // Given — no `requiresTwoFactor` at all, which is not a challenge
    repository = repositoryAnswering(acceptedChallenge);

    // When
    final result = await repository.login(email: 'a@b.c', password: 'secret');

    // Then
    final token = (result.valueOrNull! as LoggedIn).token;
    expect(token.value, 'jwt');
    expect(token.expiresAt, DateTime.utc(2030));
  });

  test(
    'GivenARefusalWithoutReason_WhenLoggingIn_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.login(email: 'a@b.c', password: 'x');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test(
    'GivenNoData_WhenLoggingIn_ThenAnIncompleteResponseIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      final result = await repository.login(email: 'a@b.c', password: 'x');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unknown);
      expect(result.failureOrNull?.errors, incompleteResponse);
    },
  );

  test('GivenAChallengeWithoutItsToken_WhenLoggingIn_ThenAnIncompleteResponseIsReturned', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{'requiresTwoFactor': true},
        },
      ),
    );

    // When
    final result = await repository.login(email: 'a@b.c', password: 'x');

    // Then
    expect(result.failureOrNull?.kind, FailureKind.unknown);
    expect(result.failureOrNull?.errors, incompleteResponse);
  });

  test(
    'GivenAChallengeWithoutMethods_WhenLoggingIn_ThenNoMethodsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': <String, dynamic>{
              'requiresTwoFactor': true,
              'challengeToken': 'challenge',
            },
          },
        ),
      );

      // When
      final result = await repository.login(email: 'a@b.c', password: 'x');

      // Then
      final challenge = result.valueOrNull! as TwoFactorRequired;
      expect(challenge.challengeToken, 'challenge');
      expect(challenge.availableMethods, isEmpty);
    },
  );

  test(
    'GivenATokenWithoutExpiry_WhenLoggingIn_ThenAnIncompleteResponseIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(tokenWithoutExpiry);

      // When
      final result = await repository.login(email: 'a@b.c', password: 'x');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unknown);
      expect(result.failureOrNull?.errors, incompleteResponse);
    },
  );

  test(
    'GivenAChallengeAnswer_WhenVerifyingTheFactor_ThenItIsPostedToTheVerify',
    () async {
      // Given
      repository = repositoryAnswering(acceptedChallenge);

      // When
      await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '123456',
      );

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/2fa/verify');
      expect(adapter.requests.single['challengeToken'], 'challenge');
    },
  );

  test(
    'GivenATokenWithoutFlags_WhenVerifyingTheFactor_ThenItIsFullAndVerified',
    () async {
      // Given
      repository = repositoryAnswering(acceptedChallenge);

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '123456',
      );

      // Then
      final token = result.valueOrNull!;
      expect(token.value, 'jwt');
      expect(token.expiresAt, DateTime.utc(2030));
      expect(token.emailVerified, isTrue);
      expect(token.processingRestricted, isFalse);
    },
  );

  test(
    'GivenARefusalWithoutReason_WhenVerifyingTheFactor_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '000000',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test(
    'GivenNoData_WhenVerifyingTheFactor_ThenAnIncompleteResponseIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      final result = await repository.verifySecondFactor(
        challengeToken: 'challenge',
        code: '123456',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unknown);
      expect(result.failureOrNull?.errors, incompleteResponse);
    },
  );

  test('GivenATokenWithoutExpiry_WhenVerifyingTheFactor_ThenAnIncompleteResponseIsReturned', () async {
    // Given
    repository = repositoryAnswering(tokenWithoutExpiry);

    // When
    final result = await repository.verifySecondFactor(
      challengeToken: 'challenge',
      code: '123456',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.unknown);
    expect(result.failureOrNull?.errors, incompleteResponse);
  });

  test(
    'GivenAnAcceptance_WhenACodeIsResent_ThenItIsPostedToTheResend',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      final result = await repository.resendSecondFactorCode(
        challengeToken: 'challenge',
      );

      // Then
      expect(result.isSuccess, isTrue);
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/2fa/challenge/resend');
    },
  );

  test('GivenARefusal_WhenACodeIsResent_ThenApiErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(refusedInEnvelope);

    // When
    final result = await repository.resendSecondFactorCode(
      challengeToken: 'challenge',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.validation);
    expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
  });

  test(
    'GivenARefusalWithoutReason_WhenACodeIsResent_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.resendSecondFactorCode(
        challengeToken: 'challenge',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test(
    'GivenAnAddress_WhenRequestingRecovery_ThenItIsPostedToTheRecovery',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      await repository.requestPasswordRecovery(email: 'a@b.c');

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/password-recovery');
    },
  );

  test(
    'GivenARefusalWithinA200_WhenRequestingRecovery_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedInEnvelope);

      // When
      final result = await repository.requestPasswordRecovery(email: 'a@b.c');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
    },
  );

  test(
    'GivenARefusalWithoutReason_WhenRequestingRecovery_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.requestPasswordRecovery(email: 'a@b.c');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test('GivenAResetToken_WhenResetting_ThenItIsPostedToTheReset', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    final result = await repository.resetPassword(
      token: 'reset-token',
      newPassword: 'new-secret',
    );

    // Then
    expect(result.isSuccess, isTrue);
    expect(adapter.methods.single, 'POST');
    expect(adapter.paths.single, '/api/auth/password-reset');
  });

  test(
    'GivenARefusalWithoutReason_WhenResetting_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.resetPassword(
        token: 'reset-token',
        newPassword: 'new-secret',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test('GivenAVerificationToken_WhenVerifyingTheAddress_ThenItIsPostedToTheVerification', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    await repository.verifyEmail(token: 'verification-token');

    // Then
    expect(adapter.methods.single, 'POST');
    expect(adapter.paths.single, '/api/auth/verify-email');
  });

  test('GivenAnAcceptanceWithoutMessages_WhenVerifyingTheAddress_ThenNoMessagesAreReturned', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    final result = await repository.verifyEmail(token: 'verification-token');

    // Then
    expect(result.isSuccess, isTrue);
    expect(result.valueOrNull, isEmpty);
  });

  test(
    'GivenARefusalWithinA200_WhenVerifyingTheAddress_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedInEnvelope);

      // When
      final result = await repository.verifyEmail(token: 'stale');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
    },
  );

  test('GivenARefusalWithoutReason_WhenVerifyingTheAddress_ThenNoErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(refusedWithoutReason);

    // When
    final result = await repository.verifyEmail(token: 'stale');

    // Then
    expect(result.failureOrNull?.kind, FailureKind.validation);
    expect(result.failureOrNull?.errors, isEmpty);
  });

  test(
    'GivenASession_WhenResendingTheVerification_ThenItIsPostedToTheResend',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      await repository.resendVerificationEmail();

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/resend-verification');
    },
  );

  test('GivenARefusalWithinA200_WhenResendingTheVerification_ThenApiErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(refusedInEnvelope);

    // When
    final result = await repository.resendVerificationEmail();

    // Then
    expect(result.failureOrNull?.kind, FailureKind.validation);
    expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
  });

  test('GivenARefusalWithoutReason_WhenResendingTheVerification_ThenNoErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(refusedWithoutReason);

    // When
    final result = await repository.resendVerificationEmail();

    // Then
    expect(result.failureOrNull?.kind, FailureKind.validation);
    expect(result.failureOrNull?.errors, isEmpty);
  });

  test(
    'GivenAnIdToken_WhenSigningInWithGoogle_ThenItIsPostedToTheGoogleExchange',
    () async {
      // Given
      repository = repositoryAnswering(acceptedGoogleExchange);

      // When
      await repository.signInWithGoogle(idToken: 'google-id-token');

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/google');
      expect(adapter.requests.single['idToken'], 'google-id-token');
      expect(adapter.requests.single['scopeId'], isNull);
    },
  );

  test(
    'GivenATokenWithoutFlags_WhenSigningInWithGoogle_ThenItIsFullAndVerified',
    () async {
      // Given
      repository = repositoryAnswering(acceptedGoogleExchange);

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
      );

      // Then
      final token = result.valueOrNull!;
      expect(token.expiresAt, DateTime.utc(2030));
      expect(token.emailVerified, isTrue);
      expect(token.processingRestricted, isFalse);
    },
  );

  test(
    'GivenARefusalWithinA200_WhenSigningInWithGoogle_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedInEnvelope);

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
    },
  );

  test('GivenARefusalWithoutReason_WhenSigningInWithGoogle_ThenNoErrorsAreReturned', () async {
    // Given
    repository = repositoryAnswering(refusedWithoutReason);

    // When
    final result = await repository.signInWithGoogle(
      idToken: 'google-id-token',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.validation);
    expect(result.failureOrNull?.errors, isEmpty);
  });

  test(
    'GivenNoData_WhenSigningInWithGoogle_ThenAnIncompleteResponseIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      final result = await repository.signInWithGoogle(
        idToken: 'google-id-token',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unknown);
      expect(result.failureOrNull?.errors, incompleteResponse);
    },
  );

  test('GivenATokenWithoutExpiry_WhenSigningInWithGoogle_ThenAnIncompleteResponseIsReturned', () async {
    // Given
    repository = repositoryAnswering(tokenWithoutExpiry);

    // When
    final result = await repository.signInWithGoogle(
      idToken: 'google-id-token',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.unknown);
    expect(result.failureOrNull?.errors, incompleteResponse);
  });

  test(
    'GivenAGoogleSession_WhenSigningOut_ThenItIsPostedToTheGoogleSignOut',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      await repository.signOutFromGoogle();

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/google/sign-out');
    },
  );

  test(
    'GivenARefusalWithinA200_WhenSigningOut_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedInEnvelope);

      // When
      final result = await repository.signOutFromGoogle();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
    },
  );

  test(
    'GivenARefusalWithoutReason_WhenSigningOut_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.signOutFromGoogle();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test(
    'GivenNoConnection_WhenSigningOut_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(noConnection);

      // When
      final result = await repository.signOutFromGoogle();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  test('GivenASession_WhenStatusRead_ThenItIsAGetOfTheStatus', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    await repository.twoFactorStatus();

    // Then
    expect(adapter.methods.single, 'GET');
    expect(adapter.paths.single, '/api/auth/2fa');
  });

  test('GivenNoFlags_WhenStatusRead_ThenEverythingIsOff', () async {
    // Given
    repository = repositoryAnswering(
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
    final result = await repository.twoFactorStatus();

    // Then
    final status = result.valueOrNull!;
    expect(status.isActive, isFalse);
    expect(status.appEnabled, isFalse);
    expect(status.emailEnabled, isFalse);
    expect(status.remainingRecoveryCodes, 0);
    expect(status.methods, isEmpty);
  });

  test('GivenOnlyTheEmailMethod_WhenStatusRead_ThenItIsListed', () async {
    // Given
    repository = repositoryAnswering(
      const StubAnswer(
        status: 200,
        body: <String, dynamic>{
          'success': true,
          'errors': <String>[],
          'data': <String, dynamic>{
            'isActive': true,
            'appEnabled': false,
            'emailEnabled': true,
            'remainingRecoveryCodes': 2,
          },
        },
      ),
    );

    // When
    final result = await repository.twoFactorStatus();

    // Then
    expect(result.valueOrNull?.emailEnabled, isTrue);
    expect(result.valueOrNull?.methods, <TwoFactorMethod>[
      TwoFactorMethod.email,
    ]);
  });

  test(
    'GivenARefusalWithinA200_WhenStatusRead_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedInEnvelope);

      // When
      final result = await repository.twoFactorStatus();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
    },
  );

  test(
    'GivenARefusalWithoutReason_WhenStatusRead_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.twoFactorStatus();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test(
    'GivenNoData_WhenStatusRead_ThenAnIncompleteResponseIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      final result = await repository.twoFactorStatus();

      // Then
      expect(result.failureOrNull?.kind, FailureKind.unknown);
      expect(result.failureOrNull?.errors, incompleteResponse);
    },
  );

  test(
    'GivenTheEmailMethod_WhenEnabled_ThenItIsPostedToTheEnableWithItsWireValue',
    () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': <String, dynamic>{'emailCodeSent': true},
          },
        ),
      );

      // When
      await repository.enableTwoFactor(
        TwoFactorMethod.email,
        currentPassword: 'secret',
      );

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/2fa/enable');
      expect(adapter.requests.single['methods'], <String>['Email']);
    },
  );

  test(
    'GivenASetupWithoutFlags_WhenEnabled_ThenNoCodeIsSaidToBeSent',
    () async {
      // Given
      repository = repositoryAnswering(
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
      final result = await repository.enableTwoFactor(
        TwoFactorMethod.email,
        currentPassword: 'secret',
      );

      // Then
      final setup = result.valueOrNull!;
      expect(setup.method, TwoFactorMethod.email);
      expect(setup.emailCodeSent, isFalse);
      expect(setup.otpAuthUri, isNull);
    },
  );

  test(
    'GivenARefusalWithinA200_WhenEnabled_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedInEnvelope);

      // When
      final result = await repository.enableTwoFactor(
        TwoFactorMethod.app,
        currentPassword: 'secret',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
    },
  );

  test(
    'GivenARefusalWithoutReason_WhenEnabled_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.enableTwoFactor(
        TwoFactorMethod.app,
        currentPassword: 'secret',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test('GivenNoData_WhenEnabled_ThenAnIncompleteResponseIsReturned', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    final result = await repository.enableTwoFactor(
      TwoFactorMethod.app,
      currentPassword: 'secret',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.unknown);
    expect(result.failureOrNull?.errors, incompleteResponse);
  });

  // A mistyped password is an input to correct, not the end of the session.
  test('GivenAWrongPassword_WhenEnabled_ThenItIsAValidation', () async {
    // Given
    repository = repositoryAnswering(wrongCredential);

    // When
    final result = await repository.enableTwoFactor(
      TwoFactorMethod.app,
      currentPassword: 'wrong',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.validation);
    expect(result.failureOrNull?.errors, <String>[
      'The password or code is incorrect.',
    ]);
  });

  test('GivenNoConnection_WhenEnabled_ThenNetworkFailureIsReturned', () async {
    // Given
    repository = repositoryAnswering(noConnection);

    // When
    final result = await repository.enableTwoFactor(
      TwoFactorMethod.app,
      currentPassword: 'secret',
    );

    // Then
    expect(result.failureOrNull?.kind, FailureKind.network);
  });

  test('GivenACode_WhenConfirmed_ThenItIsPostedToTheConfirmation', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    await repository.confirmTwoFactor(
      method: TwoFactorMethod.app,
      code: '123456',
    );

    // Then
    expect(adapter.methods.single, 'POST');
    expect(adapter.paths.single, '/api/auth/2fa/confirm');
  });

  test(
    'GivenAnAcceptanceWithoutData_WhenConfirmed_ThenNoCodesAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      final result = await repository.confirmTwoFactor(
        method: TwoFactorMethod.app,
        code: '123456',
      );

      // Then
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, isEmpty);
    },
  );

  test(
    'GivenARefusalWithoutReason_WhenConfirmed_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.confirmTwoFactor(
        method: TwoFactorMethod.email,
        code: '000000',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test(
    'GivenNoConnection_WhenConfirmed_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(noConnection);

      // When
      final result = await repository.confirmTwoFactor(
        method: TwoFactorMethod.app,
        code: '123456',
      );

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  test('GivenAnAcceptance_WhenDisabled_ThenItIsPostedToTheDisable', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    final result = await repository.disableTwoFactor(password: 'secret');

    // Then
    expect(result.isSuccess, isTrue);
    expect(adapter.methods.single, 'POST');
    expect(adapter.paths.single, '/api/auth/2fa/disable');
  });

  test('GivenACode_WhenDisabled_ThenOnlyThatFieldIsFilled', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    await repository.disableTwoFactor(code: '123456');

    // Then
    expect(adapter.requests.single['code'], '123456');
    expect(adapter.requests.single['password'], isNull);
    expect(adapter.requests.single['recoveryCode'], isNull);
  });

  test('GivenARecoveryCode_WhenDisabled_ThenOnlyThatFieldIsFilled', () async {
    // Given
    repository = repositoryAnswering(acceptedWithoutData);

    // When
    await repository.disableTwoFactor(recoveryCode: 'recovery-1');

    // Then
    expect(adapter.requests.single['recoveryCode'], 'recovery-1');
    expect(adapter.requests.single['password'], isNull);
    expect(adapter.requests.single['code'], isNull);
  });

  test(
    'GivenARefusalWithoutReason_WhenDisabled_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.disableTwoFactor(password: 'secret');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test('GivenAWrongPassword_WhenDisabled_ThenItIsAValidation', () async {
    // Given
    repository = repositoryAnswering(wrongCredential);

    // When
    final result = await repository.disableTwoFactor(password: 'wrong');

    // Then
    expect(result.failureOrNull?.kind, FailureKind.validation);
    expect(result.failureOrNull?.errors, <String>[
      'The password or code is incorrect.',
    ]);
  });

  test('GivenNoConnection_WhenDisabled_ThenNetworkFailureIsReturned', () async {
    // Given
    repository = repositoryAnswering(noConnection);

    // When
    final result = await repository.disableTwoFactor(password: 'secret');

    // Then
    expect(result.failureOrNull?.kind, FailureKind.network);
  });

  test(
    'GivenACode_WhenRegenerated_ThenItIsPostedToTheRegenerationAsTheCode',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      await repository.regenerateRecoveryCodes(code: '123456');

      // Then
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/2fa/recovery-codes/regenerate');
      expect(adapter.requests.single['code'], '123456');
      expect(adapter.requests.single['recoveryCode'], isNull);
    },
  );

  test(
    'GivenAnAcceptanceWithoutData_WhenRegenerated_ThenNoCodesAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(acceptedWithoutData);

      // When
      final result = await repository.regenerateRecoveryCodes(code: '123456');

      // Then
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, isEmpty);
    },
  );

  test(
    'GivenARefusalWithinA200_WhenRegenerated_ThenApiErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedInEnvelope);

      // When
      final result = await repository.regenerateRecoveryCodes(code: '000000');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>['Refused by the API.']);
    },
  );

  test(
    'GivenARefusalWithoutReason_WhenRegenerated_ThenNoErrorsAreReturned',
    () async {
      // Given
      repository = repositoryAnswering(refusedWithoutReason);

      // When
      final result = await repository.regenerateRecoveryCodes(code: '000000');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, isEmpty);
    },
  );

  test(
    'GivenNoConnection_WhenRegenerated_ThenNetworkFailureIsReturned',
    () async {
      // Given
      repository = repositoryAnswering(noConnection);

      // When
      final result = await repository.regenerateRecoveryCodes(code: '123456');

      // Then
      expect(result.failureOrNull?.kind, FailureKind.network);
    },
  );

  group('invitations', () {
    const accountReady = StubAnswer(
      status: 201,
      body: <String, dynamic>{
        'success': true,
        'messages': <String>['Your account is ready. You can sign in now.'],
        'errors': <String>[],
        'data': <String, dynamic>{'personId': 'person-1'},
      },
    );

    StubAnswer refusedWith(int status, String message) => StubAnswer(
      status: status,
      body: <String, dynamic>{
        'success': false,
        'errors': <String>[message],
      },
    );

    StubAnswer modeAnswer(String mode) => StubAnswer(
      status: 200,
      body: <String, dynamic>{
        'success': true,
        'errors': <String>[],
        'data': <String, dynamic>{'mode': mode},
      },
    );

    Future<Result<void>> registerIn(ApiAuthRepository repository) =>
        repository.register(
          name: 'Ada Lovelace',
          email: 'ada@example.com',
          password: 'correct horse battery',
          scopeId: 'scope-1',
          invitationCode: 'abcd efgh-ijkl-mnop',
        );

    Future<Result<void>> registerAdminIn(ApiAuthRepository repository) =>
        repository.registerAdmin(
          name: 'Grace Hopper',
          email: 'grace@example.com',
          password: 'correct horse battery',
          invitationCode: 'ABCD-EFGH-IJKL-MNOP',
        );

    test(
      'GivenAnInvitation_WhenRegistering_ThenTheCodeTravelsAsTyped',
      () async {
        // Given
        repository = repositoryAnswering(accountReady);

        // When
        await registerIn(repository);

        // Then
        expect(adapter.methods.single, 'POST');
        expect(adapter.paths.single, '/api/auth/register');
        expect(adapter.requests.single, <String, dynamic>{
          'name': 'Ada Lovelace',
          'email': 'ada@example.com',
          'password': 'correct horse battery',
          'scopeId': 'scope-1',
          'invitationCode': 'abcd efgh-ijkl-mnop',
        });
      },
    );

    test(
      'GivenACreatedAccount_WhenRegistering_ThenSuccessIsReturned',
      () async {
        // Given
        repository = repositoryAnswering(accountReady);

        // When
        final result = await registerIn(repository);

        // Then
        expect(result, isA<Success<void>>());
      },
    );

    test(
      'GivenAnInviteOnlyScope_WhenRegistering_ThenForbiddenCarriesTheApiErrors',
      () async {
        // Given
        repository = repositoryAnswering(
          refusedWith(
            403,
            'This scope accepts registrations by invitation only.',
          ),
        );

        // When
        final result = await registerIn(repository);

        // Then
        expect(result.failureOrNull?.kind, FailureKind.forbidden);
        expect(result.failureOrNull?.errors, <String>[
          'This scope accepts registrations by invitation only.',
        ]);
      },
    );

    test(
      'GivenAnInvalidCode_WhenRegistering_ThenValidationCarriesTheApiErrors',
      () async {
        // Given
        repository = repositoryAnswering(
          refusedWith(400, 'This invitation code is not valid.'),
        );

        // When
        final result = await registerIn(repository);

        // Then
        expect(result.failureOrNull?.kind, FailureKind.validation);
        expect(result.failureOrNull?.errors, <String>[
          'This invitation code is not valid.',
        ]);
      },
    );

    test(
      'GivenATakenAddress_WhenRegistering_ThenConflictCarriesTheApiErrors',
      () async {
        // Given
        repository = repositoryAnswering(
          refusedWith(
            409,
            'This address already has an account. Sign in instead.',
          ),
        );

        // When
        final result = await registerIn(repository);

        // Then
        expect(result.failureOrNull?.kind, FailureKind.conflict);
        expect(result.failureOrNull?.errors, <String>[
          'This address already has an account. Sign in instead.',
        ]);
      },
    );

    test('GivenAHeimdallInvitation_WhenRegisteringAnAdmin_ThenTheAdminEndpointGetsIt', () async {
      // Given
      repository = repositoryAnswering(accountReady);

      // When
      final result = await registerAdminIn(repository);

      // Then
      expect(result.isSuccess, isTrue);
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/admin-registration');
      expect(adapter.requests.single, <String, dynamic>{
        'name': 'Grace Hopper',
        'email': 'grace@example.com',
        'password': 'correct horse battery',
        'invitationCode': 'ABCD-EFGH-IJKL-MNOP',
      });
    });

    test('GivenClosedSignUp_WhenRegisteringAnAdmin_ThenForbiddenCarriesTheApiErrors', () async {
      // Given
      repository = repositoryAnswering(refusedWith(403, 'Sign-up is closed.'));

      // When
      final result = await registerAdminIn(repository);

      // Then
      expect(result.failureOrNull?.kind, FailureKind.forbidden);
      expect(result.failureOrNull?.errors, <String>['Sign-up is closed.']);
    });

    test(
      'GivenATakenAddress_WhenRegisteringAnAdmin_ThenConflictIsReturned',
      () async {
        // Given
        repository = repositoryAnswering(
          refusedWith(
            409,
            'This address already has an account. Sign in instead.',
          ),
        );

        // When
        final result = await registerAdminIn(repository);

        // Then
        expect(result.failureOrNull?.kind, FailureKind.conflict);
      },
    );

    Future<Result<void>> registerCustomerIn(ApiAuthRepository repository) =>
        repository.registerCustomer(
          name: 'Ada Lovelace',
          email: 'ada@example.com',
          password: 'correct horse battery',
          invitationCode: 'ABCD-EFGH-IJKL-MNOP',
        );

    test('GivenACustomerInvitation_WhenRegisteringACustomer_ThenTheCustomerEndpointGetsIt', () async {
      // Given
      repository = repositoryAnswering(accountReady);

      // When
      final result = await registerCustomerIn(repository);

      // Then
      expect(result.isSuccess, isTrue);
      expect(adapter.methods.single, 'POST');
      expect(adapter.paths.single, '/api/auth/customer-registration');
      expect(adapter.requests.single, <String, dynamic>{
        'name': 'Ada Lovelace',
        'email': 'ada@example.com',
        'password': 'correct horse battery',
        'invitationCode': 'ABCD-EFGH-IJKL-MNOP',
      });
    });

    test('GivenAnInvalidCode_WhenRegisteringACustomer_ThenAValidationFailureCarriesTheApiErrors', () async {
      // Given
      repository = repositoryAnswering(
        refusedWith(400, 'This invitation code is not valid.'),
      );

      // When
      final result = await registerCustomerIn(repository);

      // Then
      expect(result.failureOrNull?.kind, FailureKind.validation);
      expect(result.failureOrNull?.errors, <String>[
        'This invitation code is not valid.',
      ]);
    });

    test(
      'GivenNoNetwork_WhenRegisteringACustomer_ThenANetworkFailure',
      () async {
        // Given
        repository = repositoryAnswering(const StubAnswer(status: 0));

        // When
        final result = await registerCustomerIn(repository);

        // Then
        expect(result.failureOrNull?.kind, FailureKind.network);
      },
    );

    test('GivenAKind_WhenACodeIsChecked_ThenTheKindTravels', () async {
      // Given
      repository = repositoryAnswering(
        const StubAnswer(
          status: 200,
          body: <String, dynamic>{
            'success': true,
            'errors': <String>[],
            'data': <String, dynamic>{'valid': true, 'expiresAt': null},
          },
        ),
      );

      // When
      await repository.checkInvitationCode(
        code: 'abcd',
        kind: InvitationKind.customer,
      );

      // Then
      expect(adapter.requests.single, <String, dynamic>{
        'code': 'abcd',
        'kind': 'customer',
      });
    });

    test(
      'GivenACodeAndAScope_WhenChecked_ThenBothTravelAndTheAnswerIsMapped',
      () async {
        // Given
        repository = repositoryAnswering(
          const StubAnswer(
            status: 200,
            body: <String, dynamic>{
              'success': true,
              'errors': <String>[],
              'data': <String, dynamic>{
                'valid': true,
                'expiresAt': '2026-12-09T09:00:00Z',
              },
            },
          ),
        );

        // When
        final result = await repository.checkInvitationCode(
          code: 'abcd efgh-ijkl-mnop',
          scopeId: 'scope-1',
        );

        // Then
        expect(adapter.methods.single, 'POST');
        expect(adapter.paths.single, '/api/auth/invitations/check');
        expect(adapter.requests.single, <String, dynamic>{
          'code': 'abcd efgh-ijkl-mnop',
          'scopeId': 'scope-1',
        });
        expect(result.valueOrNull?.valid, isTrue);
        expect(result.valueOrNull?.expiresAt, DateTime.utc(2026, 12, 9, 9));
      },
    );

    test(
      'GivenNoScope_WhenACodeIsChecked_ThenAHeimdallCodeIsAskedAbout',
      () async {
        // Given
        repository = repositoryAnswering(
          const StubAnswer(
            status: 200,
            body: <String, dynamic>{
              'success': true,
              'errors': <String>[],
              'data': <String, dynamic>{'valid': false, 'expiresAt': null},
            },
          ),
        );

        // When
        final result = await repository.checkInvitationCode(code: 'nope');

        // Then
        expect(adapter.requests.single, <String, dynamic>{'code': 'nope'});
        expect(result.valueOrNull?.valid, isFalse);
        expect(result.valueOrNull?.expiresAt, isNull);
      },
    );

    test(
      'GivenNoScope_WhenTheModeIsRead_ThenHeimdallsIsAskedWithoutAQuery',
      () async {
        // Given
        repository = repositoryAnswering(modeAnswer('InviteOnly'));

        // When
        final result = await repository.registrationMode();

        // Then
        expect(adapter.methods.single, 'GET');
        expect(adapter.paths.single, '/api/auth/registration-mode');
        expect(adapter.queries.single, isEmpty);
        expect(adapter.uris.single.hasQuery, isFalse);
        expect(result.valueOrNull, RegistrationMode.inviteOnly);
      },
    );

    test('GivenAScope_WhenTheModeIsRead_ThenTheScopeIsAskedAbout', () async {
      // Given
      repository = repositoryAnswering(modeAnswer('OpenWithoutInvites'));

      // When
      final result = await repository.registrationMode(scopeId: 'scope-1');

      // Then
      expect(adapter.queries.single, <String, dynamic>{'scopeId': 'scope-1'});
      expect(result.valueOrNull, RegistrationMode.openWithoutInvites);
    });

    test(
      'GivenAnUnknownMode_WhenTheModeIsRead_ThenAnUnexpectedResponseIsReturned',
      () async {
        // Given
        repository = repositoryAnswering(modeAnswer('Lottery'));

        // When
        final result = await repository.registrationMode(scopeId: 'scope-1');

        // Then
        expect(result.isSuccess, isFalse);
        expect(result.failureOrNull?.errors, <String>[
          kUnexpectedResponseMessage,
        ]);
      },
    );

    test(
      'GivenAnInvitationCode_WhenSigningInWithGoogle_ThenItTravelsInTheBody',
      () async {
        // Given
        repository = repositoryAnswering(acceptedGoogleExchange);

        // When
        await repository.signInWithGoogle(
          idToken: 'google-id-token',
          scopeId: 'scope-1',
          invitationCode: 'ABCD-EFGH-IJKL-MNOP',
        );

        // Then
        expect(adapter.requests.single, <String, dynamic>{
          'idToken': 'google-id-token',
          'scopeId': 'scope-1',
          'invitationCode': 'ABCD-EFGH-IJKL-MNOP',
        });
      },
    );

    test(
      'GivenNoInvitationCode_WhenSigningInWithGoogle_ThenNoneTravels',
      () async {
        // Given
        repository = repositoryAnswering(acceptedGoogleExchange);

        // When
        await repository.signInWithGoogle(
          idToken: 'google-id-token',
          scopeId: 'scope-1',
        );

        // Then
        expect(adapter.requests.single.containsKey('invitationCode'), isFalse);
      },
    );
  });
}
