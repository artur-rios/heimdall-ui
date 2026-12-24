import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../shared/forms/field_rules.dart';
import '../../../shared/forms/form_feedback.dart';
import '../../../shared/widgets/failure_banner.dart';
import '../domain/auth_repository.dart';

/// What the sign-up form submits: the name and email trimmed, the password
/// as typed, and the invitation code as typed, only trimmed.
class SignUpInput {
  const SignUpInput({
    required this.name,
    required this.email,
    required this.password,
    required this.invitationCode,
  });

  final String name;
  final String email;
  final String password;
  final String invitationCode;
}

/// What the invitation code field says of the code in it after a check.
const String validInvitationMessage = 'Valid invitation';

/// What it says when the API would not accept the code (AF-43b).
const String invalidInvitationMessage = 'This invitation code is not valid.';

/// How many characters a code has once spaces and hyphens are set aside: 16
/// Crockford characters, shown `XXXX-XXXX-XXXX-XXXX`.
const int _codeLength = 16;

/// The sign-up by invitation form, shared by a scope's sign-up (UI-43) and
/// Heimdall's (UI-44): **Name**, **Email**, **Password**, **Confirm
/// password**, **Invitation code** and **Create account**.
///
/// The code is checked as soon as it is prefilled, or once it has 16
/// characters with spaces and hyphens set aside (FR-RG-12). It is never
/// refused for its format: the API ignores case, hyphens and spaces, so it is
/// sent as typed, only trimmed, and the API decides.
class SignUpForm extends StatefulWidget {
  const SignUpForm({
    required this.onSubmit,
    required this.onCheckCode,
    this.initialCode,
    this.busy = false,
    this.enabled = true,
    this.failure,
    this.extra,
    super.key,
  });

  /// Creates the account. The form sends nothing more while it runs.
  final Future<void> Function(SignUpInput input) onSubmit;

  /// Checks a code, as typed and trimmed; `null` when the API could not say.
  final Future<InvitationCodeCheck?> Function(String code) onCheckCode;

  /// The code an invitation link carried, which fills the field and is
  /// checked at once.
  final String? initialCode;

  /// A registration is in flight: the fields and the button are off, and the
  /// button says it is working.
  final bool busy;

  /// False while another way in, such as Google's, is in flight: the fields
  /// and the button are off, so the two cannot run at once.
  final bool enabled;

  /// What the API said to the last registration, shown as it came, and
  /// against the field it names when it names one, the code's only while the
  /// field still holds the code that was sent.
  final Failure? failure;

  /// Shown below the button: another way in, such as Google's.
  final Widget? extra;

  @override
  State<SignUpForm> createState() => SignUpFormState();
}

/// The form's state, public so the page can read the code typed in it for
/// another way in (FR-RG-15).
class SignUpFormState extends State<SignUpForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late final TextEditingController _code = TextEditingController(
    text: widget.initialCode ?? '',
  );

  /// The code, trimmed, that the last check was asked about; `null` when the
  /// field has not been checked as it now reads.
  String? _checked;
  InvitationCodeCheck? _check;

  /// The code, trimmed, that the last submission sent. A refusal of it is
  /// not a refusal of a code typed since.
  String? _submittedCode;

  /// A submission started here and not yet answered. The [SignUpForm.busy]
  /// flag arrives a frame late; this closes that frame.
  bool _sending = false;

  /// The code typed, trimmed; `null` while the field is empty.
  String? get invitationCode {
    final code = _code.text.trim();

    return code.isEmpty ? null : code;
  }

  @override
  void initState() {
    super.initState();
    _code.addListener(_codeChanged);

    if (invitationCode != null) {
      unawaited(_checkCode());
    }
  }

  @override
  void dispose() {
    _code.removeListener(_codeChanged);
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    _code.dispose();
    super.dispose();
  }

  void _codeChanged() {
    final code = _code.text.trim();

    if (code == _checked) {
      return;
    }

    // What was said of the code before no longer applies to this one; nor,
    // once it differs, does the API's refusal of the code sent.
    if (_check != null || _checked != null || _submittedCode != null) {
      setState(() {
        _checked = null;
        _check = null;
      });
    }

    if (code.replaceAll(RegExp(r'[\s-]'), '').length == _codeLength) {
      unawaited(_checkCode());
    }
  }

  Future<void> _checkCode() async {
    final code = _code.text.trim();
    _checked = code;

    final check = await widget.onCheckCode(code);

    // The field has changed since: this answer is about another code.
    if (!mounted || _code.text.trim() != code) {
      return;
    }

    setState(() => _check = check);
  }

  Future<void> _submit() async {
    if (widget.busy || !widget.enabled || _sending) {
      return;
    }

    if (!validateAndReveal(_formKey)) {
      return;
    }

    _sending = true;
    _submittedCode = _code.text.trim();

    try {
      await widget.onSubmit(
        SignUpInput(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          invitationCode: _code.text.trim(),
        ),
      );
    } finally {
      _sending = false;
    }
  }

  /// The API's error about [field], when the last refusal named it.
  String? _errorAbout(_Field field) {
    final failure = widget.failure;

    if (failure == null || failure.kind != FailureKind.validation) {
      return null;
    }

    for (final error in failure.errors) {
      if (_fieldNamedBy(error) == field) {
        return error;
      }
    }

    return null;
  }

  /// Whether the last refusal was only of the code sent, and the field now
  /// holds another: the field's rule, so the banner does not go on refusing
  /// a code the field may call valid.
  bool get _refusalAnsweredByANewCode {
    final failure = widget.failure;

    return failure != null &&
        failure.kind == FailureKind.validation &&
        failure.errors.isNotEmpty &&
        failure.errors.every((error) => _fieldNamedBy(error) == _Field.code) &&
        _submittedCode != null &&
        _code.text.trim() != _submittedCode;
  }

  @override
  Widget build(BuildContext context) {
    final failure = _refusalAnsweredByANewCode ? null : widget.failure;
    final busy = widget.busy;
    final off = busy || !widget.enabled;
    final codeError =
        (_code.text.trim() == _submittedCode
            ? _errorAbout(_Field.code)
            : null) ??
        (_check?.valid == false ? invalidInvitationMessage : null);

    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (failure != null) ...<Widget>[
              if (failure.kind == FailureKind.network)
                // AF-43f: nothing was refused, so the input stays and the
                // same submission can be sent again.
                RetryBanner(onRetry: off ? null : _submit)
              else
                // AF-43c, AF-43d, AF-43e: the API's own words, with the wait
                // a 429 asked for.
                ErrorBanner(failure: failure),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _name,
              enabled: !off,
              maxLength: nameMaxLength,
              autofillHints: const <String>[AutofillHints.name],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: _errorAbout(_Field.name),
              ),
              validator: (value) {
                final name = value?.trim() ?? '';

                if (name.isEmpty) {
                  return 'Enter your name.';
                }

                return name.length > nameMaxLength
                    ? 'Name must be at most $nameMaxLength characters.'
                    : null;
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _email,
              enabled: !off,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const <String>[AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Email',
                errorText: _errorAbout(_Field.email),
              ),
              validator: (value) {
                final email = value?.trim() ?? '';

                if (email.isEmpty) {
                  return 'Enter your email address.';
                }

                return isPlausibleEmail(email)
                    ? null
                    : 'Enter a valid email address.';
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              enabled: !off,
              obscureText: true,
              autofillHints: const <String>[AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Password',
                errorText: _errorAbout(_Field.password),
              ),
              validator: (value) =>
                  validateNewPassword(value, emptyMessage: 'Enter a password.'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmation,
              enabled: !off,
              obscureText: true,
              autofillHints: const <String>[AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              // Mismatched entries never reach the API.
              validator: (value) =>
                  value == _password.text ? null : "Passwords don't match.",
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _code,
              enabled: !off,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Invitation code',
                hintText: 'XXXX-XXXX-XXXX-XXXX',
                helperText: codeError == null && _check?.valid == true
                    ? validInvitationMessage
                    : null,
                suffixIcon: codeError == null && _check?.valid == true
                    ? const Icon(Icons.check_circle_outline)
                    : null,
                errorText: codeError,
              ),
              // Only an empty field is refused here: the format is the API's
              // to judge.
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? 'Enter your invitation code.'
                  : null,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: off ? null : _submit,
                child: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create account'),
              ),
            ),
            if (widget.extra case final Widget extra) ...<Widget>[
              const SizedBox(height: 16),
              extra,
            ],
          ],
        ),
      ),
    );
  }
}

/// The fields an API error can be shown against.
enum _Field { name, email, password, code }

/// Which field an API error names, if any: the API's field errors begin with
/// the field's name ("Email is not valid."), and an invitation code is named
/// as such.
_Field? _fieldNamedBy(String error) {
  final lower = error.toLowerCase();

  if (lower.contains('invitation code')) {
    return _Field.code;
  }

  if (lower.startsWith('name ')) {
    return _Field.name;
  }

  if (lower.startsWith('email ')) {
    return _Field.email;
  }

  if (lower.startsWith('password ')) {
    return _Field.password;
  }

  return null;
}
