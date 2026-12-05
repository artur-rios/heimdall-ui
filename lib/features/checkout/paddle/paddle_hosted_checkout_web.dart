import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../domain/hosted_checkout.dart';

const String _scriptUrl = 'https://cdn.paddle.com/paddle/v2/paddle.js';
const String _scriptId = 'paddle-js';
const Duration _loadedTimeout = Duration(seconds: 20);

/// Opens the transaction named by `_ptxn` in the page's address with
/// Paddle.js, which shows its own checkout over the page.
class PaddleHostedCheckout implements HostedCheckout {
  PaddleHostedCheckout({this.clientToken, this.environment});

  /// The provider's public client token.
  final String? clientToken;

  /// `sandbox` or `production`.
  final String? environment;

  void Function()? _onClosed;
  void Function()? _onFailed;
  Timer? _loadedWatch;
  Future<void>? _initializing;

  @override
  bool get configured =>
      (clientToken ?? '').isNotEmpty &&
      (environment == 'sandbox' || environment == 'production');

  @override
  Future<void> open({
    required Uri successUrl,
    required void Function() onClosed,
    required void Function() onFailed,
  }) async {
    _onClosed = onClosed;
    _onFailed = onFailed;

    if (!configured) {
      return;
    }

    final transaction = Uri.base.queryParameters['_ptxn'];

    // Without a transaction Paddle.js opens nothing, and the page would wait
    // for it for ever: fail before loading anything.
    if (transaction == null || transaction.isEmpty) {
      throw StateError('The address names no transaction.');
    }

    // One load and one Initialize, however often this is called; a failed
    // attempt is forgotten so that a retry starts again.
    final first = _initializing == null;
    final initializing = _initializing ??= _initialize(successUrl);

    try {
      await initializing;
    } on Object {
      _initializing = null;
      rethrow;
    }

    // Paddle.js opens the address's transaction only while it initialises.
    // Back on this page in the same document, it is opened by hand.
    if (!first) {
      final items = JSObject()..['transactionId'] = transaction.toJS;
      (_paddle['Checkout'] as JSObject).callMethod<JSAny?>('open'.toJS, items);
    }

    // Paddle.js says nothing when it opens nothing (a domain it hasn't
    // approved, a token of the other environment): no `checkout.loaded` in
    // time counts as a failure.
    _loadedWatch?.cancel();
    _loadedWatch = Timer(_loadedTimeout, _fail);
  }

  JSObject get _paddle {
    final paddle = globalContext['Paddle'];

    if (!paddle.isA<JSObject>()) {
      throw StateError('The checkout script did not provide Paddle.');
    }

    return paddle as JSObject;
  }

  Future<void> _initialize(Uri successUrl) async {
    await _loadScript().timeout(const Duration(seconds: 15));

    final paddle = _paddle;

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
  }

  void _onEvent(JSObject event) {
    final name = event['name'];

    if (!name.isA<JSString>()) {
      return;
    }

    switch ((name as JSString).toDart) {
      case 'checkout.loaded':
        _loadedWatch?.cancel();
      case 'checkout.closed':
        _loadedWatch?.cancel();
        _onClosed?.call();
      case 'checkout.error':
        _fail();
    }
  }

  void _fail() {
    _loadedWatch?.cancel();
    _onFailed?.call();
  }

  /// Adds the script once and completes when it has loaded.
  Future<void> _loadScript() {
    if (globalContext.has('Paddle')) {
      return Future<void>.value();
    }

    final existing = web.document.getElementById(_scriptId);

    if (existing != null) {
      existing.remove();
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
