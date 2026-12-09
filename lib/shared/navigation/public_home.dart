import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url]; a seam, so tests can see what was opened. `launchUrl` is one.
typedef PageOpener = Future<bool> Function(
  Uri url, {
  LaunchMode mode,
  String? webOnlyWindowName,
});

final Provider<PageOpener> pageOpenerProvider = Provider<PageOpener>(
  (ref) => launchUrl,
);

/// UI-45 — the public home page: `/` of the site the web build is served
/// from, the static page nginx serves there (what Heimdall is, its plans and
/// the waiting list's form). `null` in an installed app, which has no site
/// beside it.
final Provider<Uri?> publicHomeProvider = Provider<Uri?>(
  (ref) => kIsWeb ? Uri.base.resolve('/') : null,
);

/// Loads the public home page in place of the app, as a link to it would:
/// it is not one of the app's screens, so the router cannot show it. Does
/// nothing where there is none.
void openPublicHome(WidgetRef ref) {
  final home = ref.read(publicHomeProvider);

  if (home == null) {
    return;
  }

  unawaited(
    ref.read(pageOpenerProvider)(
      home,
      mode: LaunchMode.platformDefault,
      webOnlyWindowName: '_self',
    ),
  );
}
