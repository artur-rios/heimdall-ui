import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/secrets/screen_security.dart';
import '../../../core/secrets/secret_clipboard.dart';

/// UC-53's secret, shown once. The dialog cannot be dismissed by a tap outside,
/// Escape or Back: the only way on is to say it has been stored, because there
/// is no second chance to see it.
Future<void> showOneTimeSecretDialog(BuildContext context, String secret) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ScreenSecurityGuard(
        child: PopScope(
          canPop: false,
          child: Consumer(
            builder: (context, ref, _) => AlertDialog(
              scrollable: true,
              title: const Text('Store this secret now'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    "This is the only time the secret is shown. Store it in the application's secret store now.",
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(BifrostSpace.s12),
                    decoration: BoxDecoration(
                      // A fill on the dialog: the container tone.
                      color: BifrostColors.of(context).container,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      secret,
                      style: BifrostTextStyles.mono,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('Copy'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await ref.read(secretClipboardProvider).copy(secret);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Secret copied (cleared in 60 s where possible).',
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text("I've stored it"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
