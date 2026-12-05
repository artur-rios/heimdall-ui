import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import 'domain/hosted_checkout.dart';
import 'paddle/paddle_hosted_checkout.dart';

/// The hosted checkout of the configured payment provider, or one that says it
/// is not set up. This is the only place that chooses a provider.
final Provider<HostedCheckout> hostedCheckoutProvider =
    Provider<HostedCheckout>((ref) {
      final config = ref.watch(appConfigProvider);

      return switch (config.billingProvider) {
        'paddle' => PaddleHostedCheckout(
          clientToken: config.paddleClientToken,
          environment: config.paddleEnvironment,
        ),
        _ => const UnconfiguredHostedCheckout(),
      };
    });
