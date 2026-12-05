import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/page_title.dart';
import '../checkout_providers.dart';

/// UI-49 — the page the payment link lands on: it opens the provider's
/// checkout for the transaction named in the address.
///
/// Public, because the provider's link reaches it by a full page load in the
/// same window.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({this.isWeb = kIsWeb, this.baseUri, super.key});

  /// Whether this is the web build; the checkout opens only there.
  final bool isWeb;

  /// The page's own address, which the success address is built from.
  final Uri? baseUri;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();

    if (widget.isWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_open()));
    }
  }

  /// Opens the checkout; a failure to (the provider's script blocked or slow,
  /// no transaction in the address) shows the failed state instead of leaving
  /// the person on the spinner.
  Future<void> _open() async {
    final checkout = ref.read(hostedCheckoutProvider);

    if (!mounted || !checkout.configured) {
      return;
    }

    if (_failed) {
      setState(() => _failed = false);
    }

    final base = widget.baseUri ?? Uri.base;
    final success = Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: '/billing',
      queryParameters: <String, String>{'checkout': 'completed'},
    );

    try {
      await checkout.open(
        successUrl: success,
        onClosed: () {
          if (mounted) {
            context.go('/billing');
          }
        },
        onFailed: () {
          if (mounted) {
            setState(() => _failed = true);
          }
        },
      );
    } on Object {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final configured = ref.watch(hostedCheckoutProvider).configured;

    final Widget content;

    if (!widget.isWeb) {
      content = const Text('Checkout opens in your browser.');
    } else if (configured && _failed) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text("The secure checkout couldn't be loaded."),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => unawaited(_open()),
            child: const Text('Try again'),
          ),
          const _BillingLink(),
        ],
      );
    } else if (!configured) {
      content = const Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text("Checkout isn't set up here."),
          SizedBox(height: 12),
          _BillingLink(),
        ],
      );
    } else {
      content = const Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Opening the secure checkout…'),
          SizedBox(height: 12),
          _BillingLink(),
        ],
      );
    }

    return PageTitle(
      title: 'Checkout',
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: DefaultTextStyle(
              style: theme.textTheme.bodyLarge ?? const TextStyle(),
              textAlign: TextAlign.center,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// The way out of every state of the page: back to Billing.
class _BillingLink extends StatelessWidget {
  const _BillingLink();

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => context.go('/billing'),
    child: const Text('Billing'),
  );
}
