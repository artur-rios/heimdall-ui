import '../domain/hosted_checkout.dart';

/// Only a browser can open the checkout, so here it never is configured.
class PaddleHostedCheckout implements HostedCheckout {
  PaddleHostedCheckout({String? clientToken, String? environment});

  @override
  bool get configured => false;

  @override
  Future<void> open({
    required Uri successUrl,
    required void Function() onClosed,
    required void Function() onFailed,
  }) async {}
}
