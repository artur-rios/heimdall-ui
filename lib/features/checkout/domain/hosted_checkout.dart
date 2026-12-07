/// A payment page that a provider hosts, opened over the application.
///
/// This is the port: the checkout screen knows only this interface, and each
/// provider lives in its own folder beside it, so changing provider means
/// writing one more implementation and choosing it in `checkout_providers`.
abstract interface class HostedCheckout {
  /// Whether this build can open a checkout: the provider is chosen, set up and
  /// the target can show it.
  bool get configured;

  /// Opens the checkout of the transaction the page's address names.
  ///
  /// The provider takes the person to [successUrl] once they have paid, and
  /// calls [onClosed] if they close the checkout without paying. It calls
  /// [onFailed] if the checkout turns out not to open or to break after
  /// [open] has returned, so the page never waits for ever.
  Future<void> open({
    required Uri successUrl,
    required void Function() onClosed,
    required void Function() onFailed,
  });
}

/// What is used when no provider is chosen, or its settings are missing.
class UnconfiguredHostedCheckout implements HostedCheckout {
  const UnconfiguredHostedCheckout();

  @override
  bool get configured => false;

  @override
  Future<void> open({
    required Uri successUrl,
    required void Function() onClosed,
    required void Function() onFailed,
  }) async {}
}
