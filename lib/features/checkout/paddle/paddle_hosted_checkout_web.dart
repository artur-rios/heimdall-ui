import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../domain/hosted_checkout.dart';

const String _scriptUrl = 'https://cdn.paddle.com/paddle/v2/paddle.js';
const String _scriptId = 'paddle-js';

/// Opens the transaction named by `_ptxn` in the page's address with
/// Paddle.js, which shows its own checkout over the page.
class PaddleHostedCheckout implements HostedCheckout {
  PaddleHostedCheckout({this.clientToken, this.environment});

  /// The provider's public client token.
  final String? clientToken;

  /// `sandbox` or `production`.
  final String? environment;

  bool _initialized = false;
  void Function()? _onClosed;

  @override
  bool get configured => (clientToken ?? '').isNotEmpty;

  @override
  Future<void> open({
    required Uri successUrl,
    required void Function() onClosed,
  }) async {
    _onClosed = onClosed;

    if (!configured || _initialized) {
      return;
    }

    await _loadScript();

    final paddle = globalContext['Paddle'] as JSObject;

    if (environment == 'sandbox') {
      (paddle['Environment'] as JSObject).callMethod<JSAny?>(
        'set'.toJS,
        'sandbox'.toJS,
      );
    }

    final settings = JSObject()..['successUrl'] = successUrl.toString().toJS;
    final checkout = JSObject()..['settings'] = settings;
    final options = JSObject()
      ..['token'] = clientToken!.toJS
      ..['checkout'] = checkout
      ..['eventCallback'] = _onEvent.toJS;

    // With a transaction in the address, Paddle.js opens its checkout itself.
    paddle.callMethod<JSAny?>('Initialize'.toJS, options);
    _initialized = true;
  }

  void _onEvent(JSObject event) {
    final name = event['name'];

    if (name.isA<JSString>() &&
        (name as JSString).toDart == 'checkout.closed') {
      _onClosed?.call();
    }
  }

  /// Adds the script once and completes when it has loaded.
  Future<void> _loadScript() {
    if (globalContext.has('Paddle')) {
      return Future<void>.value();
    }

    final completer = Completer<void>();
    final script = web.HTMLScriptElement()
      ..id = _scriptId
      ..src = _scriptUrl
      ..async = true;

    script.onload = ((web.Event _) => completer.complete()).toJS;
    script.onerror = ((web.Event _) => completer.completeError(
      StateError('The checkout script could not be loaded.'),
    )).toJS;
    web.document.head?.append(script);

    return completer.future;
  }
}
