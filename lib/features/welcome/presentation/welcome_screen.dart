import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/widgets/page_title.dart';
import '../../about/presentation/about_screen.dart' show documentationUrl;
import '../domain/plans.dart';
import 'waiting_list_form.dart';

/// heimdall-api's public repository.
final Uri heimdallApiRepositoryUrl = Uri.parse(
  'https://github.com/artur-rios/heimdall-api',
);

/// heimdall-ui's public repository.
final Uri heimdallUiRepositoryUrl = Uri.parse(
  'https://github.com/artur-rios/heimdall-ui',
);

/// UI-45: what Heimdall is, its projects and plans, and the waiting list —
/// Heimdall takes customers by invitation for now.
///
/// Public, at `/welcome`: where a signed-out visitor to the web build lands,
/// and still open to someone signed in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({this.openLink = launchUrl, super.key});

  static const String whatItIsHeading = 'Sign-in for your apps';
  static const String projectsHeading = 'The projects';
  static const String pricingHeading = 'Plans';

  /// The spec's words, verbatim.
  static const String inviteOnlyNotice =
      "Heimdall is invite-only for now. Leave your email and you'll hear "
      "from us when there's a place.";

  /// The widest the content runs.
  static const double maxContentWidth = 880;

  /// Opens a link outside the application.
  final Future<bool> Function(Uri uri, {LaunchMode mode}) openLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    void open(Uri url) =>
        unawaited(openLink(url, mode: LaunchMode.externalApplication));

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 12),
      child: Text(text, style: theme.textTheme.headlineSmall),
    );

    Widget project(String name, String line, Uri url) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(name),
      subtitle: Text(line),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () => open(url),
    );

    return PageTitle(
      title: 'Heimdall',
      child: Scaffold(
        appBar: AppBar(title: const Text('Heimdall')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      whatItIsHeading,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Heimdall is an identity service for your apps: sign-in, '
                      'people and applications, a scope for each app, '
                      'two-factor and Google sign-in, and the tools data '
                      'protection asks for — export, erasure and retention.',
                      style: theme.textTheme.bodyLarge,
                    ),
                    heading(projectsHeading),
                    project(
                      'heimdall-api',
                      'The service your apps call: a .NET API over PostgreSQL.',
                      heimdallApiRepositoryUrl,
                    ),
                    project(
                      'heimdall-ui',
                      'This app: where administrators manage scopes, people '
                          'and applications.',
                      heimdallUiRepositoryUrl,
                    ),
                    project(
                      'Documentation site',
                      'Guides, the API reference and the requirements.',
                      documentationUrl,
                    ),
                    heading(pricingHeading),
                    Text(
                      'Users count across all of a plan\'s scopes. A year '
                      'costs ten months.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: <Widget>[
                        for (final plan in pricingPlans) _PlanCard(plan: plan),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => open(largerNeedsContact),
                      child: const Text('Larger needs: contact us'),
                    ),
                    const SizedBox(height: 32),
                    Text(inviteOnlyNotice, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: const WaitingListForm(),
                    ),
                    const SizedBox(height: 32),
                    const Divider(),
                    Wrap(
                      children: <Widget>[
                        TextButton(
                          onPressed: () => context.go('/login'),
                          child: const Text('Sign in'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/about'),
                          child: const Text('About'),
                        ),
                        TextButton(
                          onPressed: () => open(documentationUrl),
                          child: const Text('Documentation'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/privacy'),
                          child: const Text('Privacy notice'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/terms'),
                          child: const Text('Terms of service'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/refunds'),
                          child: const Text('Refund policy'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final PricingPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      width: 260,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(plan.name, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(plan.scopes == 1 ? '1 scope' : '${plan.scopes} scopes'),
              Text('${groupThousands(plan.users)} users'),
              const SizedBox(height: 8),
              Text(
                '\$${plan.monthlyUsd} / month',
                style: theme.textTheme.titleMedium,
              ),
              Text('\$${plan.yearlyUsd} / year'),
            ],
          ),
        ),
      ),
    );
  }
}
