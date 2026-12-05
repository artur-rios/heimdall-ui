/// The hosted checkout of the payment provider, chosen at compile time.
///
/// On the web it loads the provider's script and lets it open the checkout; on
/// every other target there is nothing to open it with.
library;

export 'paddle_hosted_checkout_stub.dart'
    if (dart.library.js_interop) 'paddle_hosted_checkout_web.dart';
