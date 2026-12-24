import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/layout/breakpoints.dart';
import '../../../shared/widgets/page_title.dart';

/// The terms of service, bundled with the application.
const String termsOfServiceAsset = 'assets/legal/terms_of_service.md';

/// The refund policy, bundled with the application.
const String refundPolicyAsset = 'assets/legal/refund_policy.md';

/// A legal text bundled as Markdown — the terms of service at `/terms` or the
/// refund policy at `/refunds`, both public, as the privacy notice is: the
/// public page links them, and the payment provider reviews them before approving payments.
class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({
    required this.title,
    required this.asset,
    this.openLink = launchUrl,
    super.key,
  });

  const LegalDocumentScreen.terms({Key? key})
    : this(title: 'Terms of service', asset: termsOfServiceAsset, key: key);

  const LegalDocumentScreen.refunds({Key? key})
    : this(title: 'Refund policy', asset: refundPolicyAsset, key: key);

  /// The widest the text runs, as the privacy notice's.
  static const double maxContentWidth = 760;

  final String title;
  final String asset;

  /// Opens a link from the text in the browser.
  final Future<bool> Function(Uri uri) openLink;

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  Future<String>? _text;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _text ??= DefaultAssetBundle.of(context).loadString(widget.asset);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padding = context.breakpoint == Breakpoint.compact ? 16.0 : 24.0;

    return PageTitle(
      title: widget.title,
      child: Scaffold(
        appBar: AppBar(
          // Opened from the public page, or straight from a link: Back with
          // nowhere to go opens the application instead.
          leading: BackButton(
            onPressed: () => context.canPop() ? context.pop() : context.go('/'),
          ),
          title: Text(widget.title),
        ),
        body: SafeArea(
          child: FutureBuilder<String>(
            future: _text,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.all(padding),
                    child: Text(
                      'This page could not be loaded.',
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final text = snapshot.data;

              if (text == null) {
                return const Center(child: CircularProgressIndicator());
              }

              return SingleChildScrollView(
                padding: EdgeInsets.all(padding),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LegalDocumentScreen.maxContentWidth,
                    ),
                    // As on the privacy notice: the renderer draws with the
                    // SDK's Material classes, which the bridge supplies.
                    // ignore: deprecated_member_use
                    child: MaterialUiCompatibilityBridge(
                      child: MarkdownBody(
                        data: text,
                        selectable: true,
                        styleSheet: MarkdownStyleSheet(
                          a: TextStyle(color: theme.colorScheme.primary),
                          h2Padding: const EdgeInsets.only(
                            top: BifrostSpace.s16,
                          ),
                        ),
                        onTapLink: (text, href, title) {
                          if (href != null) {
                            unawaited(widget.openLink(Uri.parse(href)));
                          }
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
