import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/forms/field_rules.dart';
import 'waiting_list_form_controller.dart';

/// UI-45's waiting-list form: an address, the line saying what is done with
/// it, and the button.
class WaitingListForm extends ConsumerStatefulWidget {
  const WaitingListForm({super.key});

  static const Key emailFieldKey = Key('waitingList.email');
  static const Key submitKey = Key('waitingList.submit');
  static const Key privacyLinkKey = Key('waitingList.privacy');

  /// The API's own words for an address it refuses, shown before sending.
  static const String emailInvalid = 'Enter a valid email address.';

  @override
  ConsumerState<WaitingListForm> createState() => _WaitingListFormState();
}

class _WaitingListFormState extends ConsumerState<WaitingListForm> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }

    final joined = await ref
        .read(waitingListFormControllerProvider.notifier)
        .join(_email.text);

    // Only on success: a refusal keeps what was typed, to correct or retry.
    if (joined && mounted) {
      _email.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(waitingListFormControllerProvider);
    final theme = Theme.of(context);

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextFormField(
            key: WaitingListForm.emailFieldKey,
            controller: _email,
            enabled: !state.sending,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            textInputAction: TextInputAction.send,
            decoration: const InputDecoration(labelText: 'Email'),
            validator: (value) => isPlausibleEmail(value?.trim() ?? '')
                ? null
                : WaitingListForm.emailInvalid,
            onFieldSubmitted: (_) => unawaited(_submit()),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                'We use your address only to invite you, and keep it as the ',
                style: theme.textTheme.bodySmall,
              ),
              TextButton(
                key: WaitingListForm.privacyLinkKey,
                onPressed: () => context.push('/privacy'),
                child: const Text('privacy notice'),
              ),
              Text(' says.', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: WaitingListForm.submitKey,
            onPressed: state.sending ? null : () => unawaited(_submit()),
            child: const Text('Join the waiting list'),
          ),
          if (state.message case final String message) ...<Widget>[
            const SizedBox(height: 12),
            Text(message, style: theme.textTheme.bodyMedium),
          ],
          if (state.failure case final failure?) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              failure.displayMessage,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
