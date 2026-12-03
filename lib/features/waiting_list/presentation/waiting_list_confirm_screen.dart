import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../domain/waiting_list_repository.dart';
import 'waiting_list_link_page.dart';

/// UC-71's confirm link, opened from the waiting-list email.
///
/// It confirms on open: following the link was the act, and confirming is
/// harmless to repeat — the first time is the one kept.
class WaitingListConfirmScreen extends ConsumerStatefulWidget {
  const WaitingListConfirmScreen({required this.token, super.key});

  static const Key welcomeLinkKey = Key('waitingListConfirm.welcome');

  /// The token from `?token=…`, or `null` when the link carried none.
  final String? token;

  @override
  ConsumerState<WaitingListConfirmScreen> createState() =>
      _WaitingListConfirmScreenState();
}

class _WaitingListConfirmScreenState
    extends ConsumerState<WaitingListConfirmScreen> {
  late final String? _token = widget.token?.trim();
  Result<String>? _answer;

  bool get _hasToken => _token != null && _token.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_hasToken) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_confirm());
        }
      });
    }
  }

  Future<void> _confirm() async {
    setState(() => _answer = null);
    final answer = await ref
        .read(waitingListRepositoryProvider)
        .confirm(_token!);

    if (mounted) {
      setState(() => _answer = answer);
    }
  }

  @override
  Widget build(BuildContext context) => WaitingListLinkPage(
    title: 'Waiting list',
    welcomeLinkKey: WaitingListConfirmScreen.welcomeLinkKey,
    children: switch ((_hasToken, _answer)) {
      (false, _) => <Widget>[
        Text(
          invalidWaitingListLink,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
      (true, null) => const <Widget>[
        Center(child: CircularProgressIndicator()),
      ],
      (true, final Result<String> answer) => waitingListAnswer(
        context,
        answer,
        onRetry: () => unawaited(_confirm()),
      ),
    },
  );
}
