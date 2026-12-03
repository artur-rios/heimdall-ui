import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../domain/waiting_list_repository.dart';
import 'waiting_list_link_page.dart';

/// UC-71's confirm link, opened from the waiting-list email.
///
/// It acts only on the button, as the leave page does: a mail scanner that
/// renders every link in a message must not confirm an address its owner
/// never asked to list, which is what the double opt-in is for. Pressing
/// twice is harmless — the first confirmation is the one kept.
class WaitingListConfirmScreen extends ConsumerStatefulWidget {
  const WaitingListConfirmScreen({required this.token, super.key});

  static const Key welcomeLinkKey = Key('waitingListConfirm.welcome');
  static const Key confirmButtonKey = Key('waitingListConfirm.confirm');

  /// The token from `?token=…`, or `null` when the link carried none.
  final String? token;

  @override
  ConsumerState<WaitingListConfirmScreen> createState() =>
      _WaitingListConfirmScreenState();
}

class _WaitingListConfirmScreenState
    extends ConsumerState<WaitingListConfirmScreen> {
  late final String? _token = widget.token?.trim();
  bool _sending = false;
  Result<String>? _answer;

  bool get _hasToken => _token != null && _token.isNotEmpty;

  Future<void> _confirm() async {
    setState(() {
      _sending = true;
      _answer = null;
    });
    final answer = await ref
        .read(waitingListRepositoryProvider)
        .confirm(_token!);

    if (mounted) {
      setState(() {
        _sending = false;
        _answer = answer;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WaitingListLinkPage(
      title: 'Waiting list',
      welcomeLinkKey: WaitingListConfirmScreen.welcomeLinkKey,
      children: switch ((_hasToken, _answer)) {
        (false, _) => <Widget>[
          Text(invalidWaitingListLink, style: theme.textTheme.titleMedium),
        ],
        (true, final Result<String> answer) => waitingListAnswer(
          context,
          answer,
          onRetry: () => unawaited(_confirm()),
        ),
        (true, null) => <Widget>[
          Text(
            'Confirm that you want a place on the waiting list. We will '
            'email you when there is one.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: WaitingListConfirmScreen.confirmButtonKey,
            onPressed: _sending ? null : () => unawaited(_confirm()),
            child: const Text('Confirm my place'),
          ),
        ],
      },
    );
  }
}
