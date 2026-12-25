import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app_version.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/page_title.dart';
import '../../auth/domain/session.dart';
import '../../auth/presentation/session_controller.dart';
import '../../welcome/domain/product.dart'
    show authorAddress, documentationAddress, supportAddress;
import 'about_controller.dart';

/// The author's site.
final Uri authorUrl = Uri.parse(authorAddress);

/// Where the project can be supported.
final Uri supportUrl = Uri.parse(supportAddress);

/// The project's documentation.
final Uri documentationUrl = Uri.parse(documentationAddress);

/// UI-40: what Heimdall is and who made it — the versions of this build and of
/// the API, and links to the author, to supporting the project and to its
/// documentation.
///
/// Public, at `/about`: signed in it sits in the shell like any destination;
/// signed out it is a plain page with a way back to the sign-in.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({this.openLink = launchUrl, super.key});

  /// The widest the content runs, as on the sign-in screen.
  static const double maxContentWidth = 420;

  /// Opens a link outside the application.
  final Future<bool> Function(Uri uri, {LaunchMode mode}) openLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = _AboutContent(openLink: openLink);

    if (ref.watch(sessionControllerProvider) is Authenticated) {
      return AppShell(
        currentRoute: '/about',
        title: const Text('About'),
        body: SingleChildScrollView(
          // The page's insets, so the content starts under the title.
          padding: pageInsets(context),
          child: Align(alignment: Alignment.topLeft, child: content),
        ),
      );
    }

    return PageTitle(
      title: 'About',
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/login'),
          ),
          title: const Text('About'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}

class _AboutContent extends ConsumerWidget {
  const _AboutContent({required this.openLink});

  final Future<bool> Function(Uri uri, {LaunchMode mode}) openLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final apiVersion = ref.watch(aboutControllerProvider);

    final apiLabel = switch (apiVersion) {
      AsyncData(:final value) when value != null => 'API version $value',
      AsyncLoading() => 'API version …',
      _ => 'API version unavailable',
    };

    Widget link(IconData icon, String label, Uri url) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () =>
          unawaited(openLink(url, mode: LaunchMode.externalApplication)),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AboutScreen.maxContentWidth),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Heimdall', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(appVersionLabel, style: theme.textTheme.bodyLarge),
          Text(apiLabel, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
          link(Icons.person_outline, 'Author: Artur Rios', authorUrl),
          link(Icons.favorite_border, 'Support the project', supportUrl),
          link(Icons.menu_book_outlined, 'Documentation', documentationUrl),
        ],
      ),
    );
  }
}
