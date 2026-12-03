import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../../../shared/widgets/page_title.dart';

/// What a link carrying no token answers, in the API's own words for a token
/// it does not know: the page says no more than the API would.
const String invalidWaitingListLink = "This link isn't valid.";

/// The frame both waiting-list link pages share: a title, what happened, and
/// a way to the public page.
class WaitingListLinkPage extends StatelessWidget {
  const WaitingListLinkPage({
    required this.title,
    required this.children,
    this.welcomeLinkKey,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final Key? welcomeLinkKey;

  @override
  Widget build(BuildContext context) => PageTitle(
    title: title,
    child: Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ...children,
                  const SizedBox(height: 24),
                  TextButton(
                    key: welcomeLinkKey,
                    onPressed: () => context.go('/welcome'),
                    child: const Text('About Heimdall and its plans'),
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

/// The answer to a link's request: the server's message, or its refusal. A
/// network failure offers [onRetry], since the request never arrived.
List<Widget> waitingListAnswer(
  BuildContext context,
  Result<String> answer, {
  required VoidCallback onRetry,
}) => switch (answer) {
  Success(:final value) => <Widget>[
    Text(value, style: Theme.of(context).textTheme.titleMedium),
  ],
  FailureResult(:final failure) when failure.kind == FailureKind.network =>
    <Widget>[RetryBanner(onRetry: onRetry)],
  FailureResult(:final failure) => <Widget>[ErrorBanner(failure: failure)],
};
