import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/notice.dart';
import '../../auth/domain/session.dart';
import '../../auth/presentation/session_controller.dart';
import '../domain/scope.dart';
import 'scope_detail_controller.dart';
import 'scope_list_controller.dart';

/// What the notice on a suspended scope says (stage 2c).
const String suspendedScopeNotice =
    "This scope's account is suspended. Its apps can't sign anyone in, and "
    'nothing in it can be created or changed.';

/// Whether the account paying for a scope is suspended.
///
/// Read from the scope the detail controller already holds when that says the
/// scope accepts changes; otherwise (suspended, or no scope held: a deep link
/// or a reload) it is read from the API.
///
/// Only a confirmed `true` counts: while the scope is being read, or when
/// reading it fails, the screen offers its actions as before, and the API,
/// which decides in the end, refuses a change with its own message.
final scopeSuspendedProvider = FutureProvider.autoDispose.family<bool, String>((
  ref,
  scopeId,
) async {
  // The last scope the detail held stays while it reloads, so the check
  // neither flickers nor reads the scope a second time.
  Scope? last;
  final known = ref.watch(
    scopeDetailControllerProvider(scopeId).select((state) {
      if (state is ScopeDetailLoaded) {
        last = state.scope;
      } else if (state is! ScopeDetailLoading) {
        last = null;
      }

      return last;
    }),
  );

  // Only a cached "open" is trusted: it errs towards offering an action the
  // API still refuses. A cached "suspended" may predate a payment that
  // restored the account, so it is checked with the API.
  if (known != null && known.acceptsChanges) {
    return false;
  }

  try {
    final result = await ref.read(scopeRepositoryProvider).getById(scopeId);

    return !(result.valueOrNull?.acceptsChanges ?? true);
  } on Object {
    return false;
  }
});

/// Whether the scope's account is suspended, as [scopeSuspendedProvider] has it.
bool scopeIsSuspended(WidgetRef ref, String scopeId) =>
    ref.watch(scopeSuspendedProvider(scopeId)).value ?? false;

/// Whether the screen offers this caller the create and edit actions of the
/// scope: not on a suspended scope, except to a System Admin, whom the API
/// never refuses.
bool scopeOffersChanges(WidgetRef ref, String scopeId) =>
    _isSystemAdmin(ref) || !scopeIsSuspended(ref, scopeId);

/// [scopeOffersChanges] for a screen that already holds the [scope].
bool scopeOffersChangesTo(WidgetRef ref, Scope scope) =>
    scope.acceptsChanges || _isSystemAdmin(ref);

/// Whether the person may change a scope's email sender: a System Admin only
/// (FR-SR-16, TH-71), since the addresses Heimdall may send from include every
/// first-party application's.
bool maySetScopeSender(WidgetRef ref) => _isSystemAdmin(ref);

bool _isSystemAdmin(WidgetRef ref) {
  final session = ref.watch(sessionControllerProvider);

  return session is Authenticated && session.principal.isSystemAdmin;
}

/// The notice at the top of a suspended scope's screens; nothing otherwise.
/// A System Admin sees it too, though they keep every action.
///
/// A screen that already holds the [scope] passes it, and nothing is read.
class SuspendedScopeNotice extends ConsumerWidget {
  const SuspendedScopeNotice({required this.scopeId, this.scope, super.key});

  final String scopeId;

  /// The scope the screen holds, when it does.
  final Scope? scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final held = scope;

    if (held == null ? !scopeIsSuspended(ref, scopeId) : held.acceptsChanges) {
      return const SizedBox.shrink();
    }

    return const Padding(
      padding: EdgeInsets.only(bottom: BifrostSpace.s16),
      child: Notice(
        suspendedScopeNotice,
        icon: Icons.pause_circle_outline,
        isError: true,
      ),
    );
  }
}
