import 'package:dio/dio.dart';

import '../result/result.dart';

/// One page of a `PaginatedOutput<T>` response.
class Page<T> {
  const Page({
    required this.items,
    required this.pageNumber,
    required this.pageSize,
    required this.totalItems,
    required this.totalPages,
  });

  final List<T> items;
  final int pageNumber;
  final int pageSize;
  final int totalItems;
  final int totalPages;

  bool get hasNextPage => pageNumber < totalPages;
}

List<String> _errorsOf(Map<String, dynamic> json) =>
    (json['errors'] as List<dynamic>? ?? const <dynamic>[])
        .map((error) => error.toString())
        .toList(growable: false);

/// The API's canonical messages for a `401` that refuses a credential typed
/// into the request — a password or a second factor — rather than the bearer
/// token.
///
/// The API answers both with the same status (its message-to-status maps put
/// `PasswordOrCodeIncorrect`, `FactorInvalid`, `PasswordMismatch`, and
/// `CredentialNotAccepted` on `401`, next to the token refusals), so the
/// message is the only thing that tells "you mistyped it" from "your session
/// is over". The first must leave the session and a login challenge alone;
/// only the second ends them.
///
/// The older messages stay: an API from before its re-authentication budget
/// still sends them.
const Set<String> credentialRejections = <String>{
  // AuthMessages.PasswordOrCodeIncorrect — the one refusal for every
  // re-authentication under a token: a wrong or missing password or code, or
  // a paused budget, when enabling, confirming (which used to answer 400),
  // disabling, regenerating recovery codes, changing one's own address, or
  // asking for erasure.
  'The password or code is incorrect.',
  // TwoFactorMessages.FactorInvalid — a wrong code at sign-in (AF-02a), and
  // on older APIs when disabling (AF-09d) or regenerating recovery codes.
  'The code or recovery code is missing, incorrect, or already used.',
  // TwoFactorMessages.PasswordMismatch — the password given to disable, on
  // older APIs.
  'The current password is incorrect.',
  // ErasureMessages.CredentialNotAccepted — a Google User's re-authentication
  // for erasure.
  'The credential presented was not accepted.',
};

/// Whether [body] is an envelope refusing a credential the caller typed,
/// rather than the token the request was made under.
bool rejectsSubmittedCredential(Object? body) =>
    body is Map<String, dynamic> &&
    _errorsOf(body).any(credentialRejections.contains);

/// Unwraps a `DataOutput<T>` envelope into a [Result].
///
/// An envelope that reports failure carries the reason in `errors`; the HTTP
/// status is not consulted here, because the API answers unsuccessfully within
/// a 2xx often enough that the body is the reliable signal.
Result<T> unwrapData<T>(
  Map<String, dynamic> json,
  T Function(Object? data) parse,
) {
  if (json['success'] != true) {
    return FailureResult<T>(
      Failure(kind: FailureKind.validation, errors: _errorsOf(json)),
    );
  }

  return Success<T>(parse(json['data']));
}

/// Unwraps a `PaginatedOutput<T>` envelope into a [Result] carrying a [Page].
Result<Page<T>> unwrapPage<T>(
  Map<String, dynamic> json,
  T Function(Object? item) parse,
) {
  if (json['success'] != true) {
    return FailureResult<Page<T>>(
      Failure(kind: FailureKind.validation, errors: _errorsOf(json)),
    );
  }

  final data = json['data'] as List<dynamic>? ?? const <dynamic>[];

  return Success<Page<T>>(
    Page<T>(
      items: data.map(parse).toList(growable: false),
      pageNumber: json['pageNumber'] as int? ?? 1,
      pageSize: json['pageSize'] as int? ?? data.length,
      totalItems: json['totalItems'] as int? ?? data.length,
      totalPages: json['totalPages'] as int? ?? 1,
    ),
  );
}

/// The [Failure] for an answer the client could not read (see
/// [guardUnexpected]).
Failure failureFromUnexpected() => const Failure(
  kind: FailureKind.unknown,
  errors: <String>[kUnexpectedResponseMessage],
);

/// Runs a repository [call], turning the two shapes a malformed 2xx body takes
/// in the generated client — an [Exception] such as a `FormatException`, and a
/// `TypeError` from a failed cast — into a [FailureResult].
///
/// A list screen that let either escape would stay on its placeholder for good,
/// with no error panel and no Retry. Any other [Error] is a bug and still
/// propagates.
Future<Result<T>> guardUnexpected<T>(Future<Result<T>> Function() call) async {
  try {
    return await call();
  } on Exception {
    return FailureResult<T>(failureFromUnexpected());
  } on TypeError {
    return FailureResult<T>(failureFromUnexpected());
  }
}

/// Maps what a call through the generated client threw onto a [Failure], for a
/// repository's `catch`.
///
/// A [DioException] — no answer, or a non-2xx — goes through
/// [failureFromDioException]. A 2xx the client could not read goes through
/// [failureFromUnexpected], as [guardUnexpected] does: the generated models
/// refuse a key the specification does not declare (json_serializable's
/// `UnrecognizedKeysException`), a `null` where it promises a value
/// (`DisallowedNullValueException`), and a value of the wrong type (a
/// `TypeError`). Any other [Error] is a bug, and is rethrown with its
/// [stackTrace].
Failure failureFromRequest(Object error, StackTrace stackTrace) =>
    switch (error) {
      final DioException error => failureFromDioException(error),
      Exception() || TypeError() => failureFromUnexpected(),
      _ => Error.throwWithStackTrace(error, stackTrace),
    };

/// Maps a transport or HTTP failure onto the domain's [Failure] model.
Failure failureFromDioException(DioException error) {
  final response = error.response;

  if (response == null) {
    return Failure(
      kind: switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError => FailureKind.network,
        // The code cancels a request only on purpose (a screen that is
        // closing), and nobody is waiting to retry that.
        DioExceptionType.cancel => FailureKind.unknown,
        // Everything else without an answer — `unknown` (some web XHR
        // failures) and `badCertificate` — is the API being out of reach,
        // which Retry can fix.
        _ => FailureKind.network,
      },
      errors: const <String>[],
      // Never Dio's own text ("The connection errored: …"), which is written
      // for developers; a person is told what they can do about it.
      message: kUnreachableMessage,
    );
  }

  final body = response.data;
  final errors = body is Map<String, dynamic>
      ? _errorsOf(body)
      : const <String>[];

  return Failure(
    kind: switch (response.statusCode) {
      400 || 422 => FailureKind.validation,
      // A mistyped password or code is a rejection of the input, which the
      // screen lets the person correct; it says nothing about the session.
      401 when rejectsSubmittedCredential(body) => FailureKind.validation,
      401 => FailureKind.unauthorized,
      402 => FailureKind.paymentRequired,
      403 => FailureKind.forbidden,
      404 => FailureKind.notFound,
      409 => FailureKind.conflict,
      429 => FailureKind.rateLimited,
      final int status when status >= 500 => FailureKind.server,
      _ => FailureKind.unknown,
    },
    errors: errors,
    retryAfter: response.statusCode == 429 ? _retryAfterOf(response) : null,
  );
}

/// `Retry-After` as whole seconds (RFC 9110 §10.2.3): digits only, held to
/// [kMaxRetryAfter]. Zero, a sign, a fraction or anything else pauses nothing.
/// The HTTP-date form is not used by the API and is ignored rather than
/// guessed at.
Duration? _retryAfterOf(Response<dynamic> response) {
  // `value` throws on a repeated header; a proxy may add one of its own.
  final raw = response.headers['retry-after']?.firstOrNull?.trim();

  if (raw == null || !_delaySeconds.hasMatch(raw)) {
    return null;
  }

  // Past nine significant digits the value is over the cap anyway, and might
  // not fit an int at all.
  final digits = raw.replaceFirst(RegExp('^0+'), '');

  if (digits.isEmpty) {
    return null;
  }

  final seconds = digits.length > 9 ? null : int.parse(digits);

  return seconds == null || seconds > kMaxRetryAfter.inSeconds
      ? kMaxRetryAfter
      : Duration(seconds: seconds);
}

final RegExp _delaySeconds = RegExp(r'^[0-9]+$');
