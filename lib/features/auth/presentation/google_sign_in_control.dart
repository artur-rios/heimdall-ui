import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../domain/google_sign_in_gateway.dart';
import 'google_button.dart';
import 'session_controller.dart';

/// The Google sign-in control, in whichever form this target allows.
///
/// Two shapes, one behaviour: where the application may drive the flow it
/// offers its own button; where Google insists on rendering the button itself
/// the ID token arrives on a stream instead, and this listens for it. Either
/// way the exchange, and everything that can go wrong with it, is the same.
class GoogleSignInControl extends ConsumerStatefulWidget {
  const GoogleSignInControl({
    required this.enabled,
    this.invitationCode,
    this.onExchangingChanged,
    super.key,
  });

  /// False while the credentials form is submitting, so the two routes in
  /// cannot be taken at once.
  final bool enabled;

  /// Reads the invitation code typed beside the control, when there is one
  /// (FR-RG-15: `/sign-up`). Read when Google answers, so the code sent is the
  /// one in the field then; `null` sends none.
  final String? Function()? invitationCode;

  /// Told `true` when an exchange with Heimdall starts and `false` when it
  /// ends, so a form beside the control can stay off meanwhile. The end is
  /// told even if the control has gone by then: the exchange has ended all
  /// the same.
  final ValueChanged<bool>? onExchangingChanged;

  @override
  ConsumerState<GoogleSignInControl> createState() =>
      _GoogleSignInControlState();
}

class _GoogleSignInControlState extends ConsumerState<GoogleSignInControl> {
  StreamSubscription<GoogleIdTokenObtained>? _tokens;

  Failure? _failure;
  bool _exchanging = false;

  @override
  void initState() {
    super.initState();

    final gateway = ref.read(googleSignInGatewayProvider);

    if (gateway.availability == GoogleSignInAvailability.platformControl) {
      // The SDK must be ready before its button can render, and the button is
      // what starts the flow — so there is nothing to await it beside.
      unawaited(gateway.initialize());
      _tokens = gateway.idTokens.listen(
        (obtained) => unawaited(_exchange(obtained.idToken)),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_tokens?.cancel());
    super.dispose();
  }

  /// Runs the flow ourselves, on a target that permits it.
  Future<void> _signIn() async {
    setState(() {
      _exchanging = true;
      _failure = null;
    });
    // Kept: the control may be gone, or rebuilt, by the time this ends.
    final onExchangingChanged = widget.onExchangingChanged;
    onExchangingChanged?.call(true);

    final result = await _settled(
      () => ref
          .read(sessionControllerProvider.notifier)
          .signInWithGoogle(invitationCode: widget.invitationCode?.call()),
    );
    onExchangingChanged?.call(false);

    if (!mounted) {
      return;
    }

    // AF-06c: a cancellation comes back successful and changes nothing, so the
    // screen is exactly as the user left it.
    setState(() {
      _exchanging = false;
      _failure = result.failureOrNull;
    });
  }

  /// Exchanges a token that arrived from Google's own button.
  Future<void> _exchange(String idToken) async {
    // Google may send a token again while the first is being exchanged; the
    // second would be a second sign-in for the same click. Nor may one be
    // taken while the credentials form submits: on the web, Google's button is
    // an iframe that pointer-ignoring in Flutter cannot reach.
    if (_exchanging || !widget.enabled) {
      return;
    }

    setState(() {
      _exchanging = true;
      _failure = null;
    });
    // Kept: the control may be gone, or rebuilt, by the time this ends.
    final onExchangingChanged = widget.onExchangingChanged;
    onExchangingChanged?.call(true);

    final result = await _settled(
      () => ref
          .read(sessionControllerProvider.notifier)
          .exchangeGoogleIdToken(
            idToken,
            invitationCode: widget.invitationCode?.call(),
          ),
    );
    onExchangingChanged?.call(false);

    if (!mounted) {
      return;
    }

    setState(() {
      _exchanging = false;
      _failure = result.failureOrNull;
    });
  }

  /// Runs [attempt], turning anything it throws into a failure, so the control
  /// always stops waiting and offers itself again.
  static Future<Result<void>> _settled(
    Future<Result<void>> Function() attempt,
  ) async {
    try {
      return await attempt();
    } on Object {
      return const FailureResult<void>(_unexpected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final availability = ref.watch(googleSignInGatewayProvider).availability;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // AF-06b and AF-06d both land here: what Heimdall said, shown as it
        // came, with the credentials form untouched above it.
        if (_failure case final Failure failure) ...<Widget>[
          ErrorBanner(failure: failure),
          const SizedBox(height: 16),
        ],
        if (_exchanging)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(BifrostSpace.s8),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else
          switch (availability) {
            GoogleSignInAvailability.interactive => OutlinedButton.icon(
              onPressed: widget.enabled ? _signIn : null,
              icon: const Icon(Icons.account_circle_outlined),
              label: const Text('Continue with Google'),
            ),
            // Google's button cannot be greyed out, so while the credentials
            // form submits it is made unreachable instead.
            GoogleSignInAvailability.platformControl => IgnorePointer(
              ignoring: !widget.enabled,
              child: buildPlatformGoogleButton(),
            ),
            // AF-06e: the screen already withholds this control, so reaching
            // here would be a bug rather than a state to render.
            GoogleSignInAvailability.unsupported => const SizedBox.shrink(),
          },
      ],
    );
  }
}

/// What the control says when signing in with Google failed in a way that
/// carries no message of its own.
const Failure _unexpected = Failure(
  kind: FailureKind.unknown,
  errors: <String>['Signing in with Google failed. Try again.'],
);
