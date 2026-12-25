import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Heimdall's themes: Bifrost's, with Heimdall's accent.
///
/// Bifrost returns the same instance for the same accent, so building them on
/// every call is free.
ThemeData buildLightTheme() =>
    BifrostTheme.light(accent: BifrostAccents.heimdall);

ThemeData buildDarkTheme() =>
    BifrostTheme.dark(accent: BifrostAccents.heimdall);
