import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../domain/waiting_list_repository.dart';
import 'waiting_list_link_page.dart';

/// UC-71's leave link, opened from the waiting-list email.
///
/// It acts only on the button: a mail scanner that follows every link in a
/// message must not take anyone off the list.
class WaitingListLeaveScreen extends ConsumerStatefulWidget {
  const WaitingListLeaveScreen({required this.token, super.key});

  static const Key leaveButtonKey = Key('waitingListLeave.leave');

  /// The token from `?token=…`, or `null` when the link carried none.
  final String? token;

  @override
  ConsumerState<WaitingListLeaveScreen> createState() =>
      _WaitingListLeaveScreenState();
}

class _WaitingListLeaveScreenState
    extends ConsumerState<WaitingListLeaveScreen> {
  late final String? _token = widget.token?.trim();
  bool _sending = false;
  Result<String>? _answer;

  bool get _hasToken => _token != null && _token.isNotEmpty;

  Future<void> _leave() async {
    setState(() {
      _sending = true;
      _answer = null;
    });
    final answer = await ref.read(waitingListRepositoryProvider).leave(_token!);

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
      title: 'Leave the waiting list',
      children: switch ((_hasToken, _answer)) {
        (false, _) => <Widget>[
          Text(invalidWaitingListLink, style: theme.textTheme.titleMedium),
        ],
        (true, Success()) => waitingListAnswer(
          context,
          _answer!,
          onRetry: () => unawaited(_leave()),
        ),
        (true, _) => <Widget>[
          Text(
            'Leaving removes your address from the waiting list, and you '
            'will not be invited.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: WaitingListLeaveScreen.leaveButtonKey,
            onPressed: _sending ? null : () => unawaited(_leave()),
            child: const Text('Leave the waiting list'),
          ),
          if (_answer case final FailureResult<String> refused) ...<Widget>[
            const SizedBox(height: 16),
            ...waitingListAnswer(
              context,
              refused,
              onRetry: () => unawaited(_leave()),
            ),
          ],
        ],
      },
    );
  }
}
