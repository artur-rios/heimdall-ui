import 'package:material_ui/material_ui.dart';

import 'admin_sign_up_screen.dart' show heimdallSignUpClosedMessage;
import 'sign_up_controller.dart';
import 'sign_up_page.dart';

/// UI-47 — `/customer-sign-up`, where a person invited as a customer creates
/// their account with the code they were sent (UC-74): a Scope Admin with no
/// scope yet, and a customer account.
///
/// Reached from the emailed link only, as `/admin-sign-up` is. The form is
/// UI-43's, checked against Heimdall for a customer code, and offers no
/// Google sign-up.
class CustomerSignUpScreen extends StatelessWidget {
  const CustomerSignUpScreen({this.initialCode, super.key});

  /// The code an invitation link carried (FR-RG-16), or `null`.
  final String? initialCode;

  @override
  Widget build(BuildContext context) => SignUpPage(
    title: 'Create your customer account',
    target: SignUpTarget.customer,
    unavailableMessage: heimdallSignUpClosedMessage,
    initialCode: initialCode,
  );
}
