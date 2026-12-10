import 'dart:io';

import 'src/static_pages.dart';

/// Writes the public home, pricing, About and legal pages into the web build:
/// `/`, `/pricing`, `/about`, `/legal`, `/terms`, `/privacy` and `/refunds` as
/// plain HTML, which `docker/nginx.conf` serves at those paths in place of the
/// Flutter app.
///
/// Run from the repository root, after `flutter build web`:
///
/// ```
/// dart run tool/build_static_pages.dart [<directory>] [<api-base-url>]
/// ```
///
/// The defaults are `build/web` and `http://localhost:8080`, the app's own
/// default. Pass the `HEIMDALL_API_BASE_URL` the app was built with: the
/// pages' scripts read the prices from that API, and the home page's sends
/// the waiting list's form to it.
///
/// The legal pages are generated from the Markdown the app bundles, the
/// pricing page from `lib/features/welcome/domain/plans.dart`, and the home
/// page from that and `lib/features/welcome/domain/product.dart`, the
/// product's words, so nothing here is a copy that could drift: change
/// those, and the next build carries it.
/// The pages are written to `<directory>/static-pages/`, which is emptied
/// first.
void main(List<String> arguments) {
  final directory = arguments.isNotEmpty ? arguments[0] : 'build/web';
  final apiBaseUrl = arguments.length > 1
      ? arguments[1]
      : 'http://localhost:8080';

  if (!File('$directory/index.html').existsSync()) {
    stderr.writeln(
      'tool/build_static_pages.dart: $directory/index.html is missing; '
      'run flutter build web first',
    );
    exitCode = 2;

    return;
  }

  final Map<String, String> pages;

  try {
    pages = buildStaticPages(
      termsOfService: File('assets/legal/terms_of_service.md')
          .readAsStringSync(),
      refundPolicy: File('assets/legal/refund_policy.md').readAsStringSync(),
      privacyNotice: File('assets/privacy/privacy_notice.md')
          .readAsStringSync(),
      apiBaseUrl: apiBaseUrl,
    );
  } on ArgumentError catch (error) {
    stderr.writeln('tool/build_static_pages.dart: ${error.message}');
    exitCode = 2;

    return;
  } on FormatException catch (error) {
    stderr.writeln(
      'tool/build_static_pages.dart: ${error.message}: ${error.source}',
    );
    exitCode = 2;

    return;
  }

  final target = Directory('$directory/$staticPagesFolder');

  if (target.existsSync()) {
    target.deleteSync(recursive: true);
  }

  target.createSync(recursive: true);

  for (final MapEntry(key: name, value: html) in pages.entries) {
    File('${target.path}/$name').writeAsStringSync(html);
  }

  File('tool/$pricingScriptSource').copySync('$directory/$pricingScriptPath');
  File('tool/$homeScriptSource').copySync('$directory/$homeScriptPath');
  File('tool/$waitingListScriptSource')
      .copySync('$directory/$waitingListScriptPath');

  stdout.writeln(
    'wrote ${pages.length} pages and their scripts to ${target.path}',
  );
}
