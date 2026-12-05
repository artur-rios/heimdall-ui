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
/// Public, because the provider's link opens it in a fresh window.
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
  @override
  void initState() {
    super.initState();

    if (!widget.isWeb) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final checkout = ref.read(hostedCheckoutProvider);

      if (!mounted || !checkout.configured) {
        return;
      }

      final base = widget.baseUri ?? Uri.base;
      final success = Uri(
        scheme: base.scheme,
        host: base.host,
        port: base.hasPort ? base.port : null,
        path: '/billing',
        queryParameters: <String, String>{'checkout': 'completed'},
      );

      unawaited(
        checkout.open(
          successUrl: success,
          onClosed: () {
            if (mounted) {
              context.go('/billing');
            }
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final configured = ref.watch(hostedCheckoutProvider).configured;

    final Widget content;

    if (!widget.isWeb) {
      content = const Text('Checkout opens in your browser.');
    } else if (!configured) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text("Checkout isn't set up here."),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => context.go('/billing'),
            child: const Text('Billing'),
          ),
        ],
      );
    } else {
      content = const Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Opening the secure checkout…'),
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
