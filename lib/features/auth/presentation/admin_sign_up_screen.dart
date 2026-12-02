import 'package:material_ui/material_ui.dart';

import 'sign_up_controller.dart';
import 'sign_up_page.dart';

/// What `/admin-sign-up` says while Heimdall is Closed (AF-44a): the API's
/// own words for the same refusal.
const String heimdallSignUpClosedMessage = 'Sign-up is closed.';

/// UI-44 — `/admin-sign-up`, where a person invited by a System Admin creates
/// their administrator account with the code they were sent.
///
/// Reached from the emailed link only: the sign-in screen does not link here.
/// The form is UI-43's, checked against Heimdall rather than a scope, and
/// offers no Google sign-up (FR-RG-17).
class AdminSignUpScreen extends StatelessWidget {
  const AdminSignUpScreen({this.initialCode, super.key});

  /// The code an invitation link carried (FR-RG-16), or `null`.
  final String? initialCode;

  @override
  Widget build(BuildContext context) => SignUpPage(
    title: 'Create your administrator account',
    target: SignUpTarget.heimdall,
    unavailableMessage: heimdallSignUpClosedMessage,
    initialCode: initialCode,
  );
}
