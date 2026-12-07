import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import 'domain/hosted_checkout.dart';
import 'paddle/paddle_hosted_checkout.dart';

/// The hosted checkout of the configured payment provider, or one that says it
/// is not set up. This is the only place that chooses a provider.
final Provider<HostedCheckout> hostedCheckoutProvider =
    Provider<HostedCheckout>((ref) {
      final config = ref.watch(appConfigProvider);

      final environment = config.paddleEnvironment;

      // Only these two are Paddle's environments; anything else is a mistake
      // in the settings, and is treated as not set up rather than guessed at.
      final environmentKnown =
          environment == 'sandbox' || environment == 'production';

      return switch (config.billingProvider) {
        'paddle' when environmentKnown => PaddleHostedCheckout(
          clientToken: config.paddleClientToken,
          environment: config.paddleEnvironment,
        ),
        _ => const UnconfiguredHostedCheckout(),
      };
    });
