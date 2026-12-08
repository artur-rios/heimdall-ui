import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../features/applications/presentation/application_create_controller.dart';
import '../features/applications/presentation/application_detail_controller.dart';
import '../features/applications/presentation/application_list_controller.dart';
import '../features/applications/presentation/owner_names.dart';
import '../features/applications/presentation/pending_secret.dart';
import '../features/audit_log/presentation/audit_log_controller.dart';
import '../features/auth/presentation/email_verification_controller.dart';
import '../features/auth/presentation/sign_up_controller.dart';
import '../features/auth/presentation/verification_banner.dart';
import '../features/customer_accounts/presentation/billing_controller.dart';
import '../features/customer_accounts/presentation/customer_accounts_controller.dart';
import '../features/customer_accounts/presentation/my_customer_account.dart';
import '../features/data_rights/presentation/restricted_session_controller.dart';
import '../features/erasure_requests/presentation/erasure_request_list_controller.dart';
import '../features/google_users/presentation/google_user_detail_controller.dart';
import '../features/google_users/presentation/google_user_list_controller.dart';
import '../features/home/presentation/dashboard_controller.dart';
import '../features/permissions/presentation/permission_create_controller.dart';
import '../features/permissions/presentation/permission_detail_controller.dart';
import '../features/permissions/presentation/permission_list_controller.dart';
import '../features/persons/presentation/person_create_controller.dart';
import '../features/persons/presentation/person_detail_controller.dart';
import '../features/persons/presentation/person_list_controller.dart';
import '../features/persons/presentation/scope_admin_picker_controller.dart';
import '../features/persons/presentation/scope_members.dart';
import '../features/profile/presentation/profile_controller.dart';
import '../features/profile/presentation/two_factor_controller.dart';
import '../features/registration/presentation/invitation_list_controller.dart';
import '../features/registration/presentation/send_invitations_controller.dart';
import '../features/registration/presentation/system_settings_controller.dart';
import '../features/scope_invitations/presentation/scope_invitations_controller.dart';
import '../features/scopes/presentation/pending_registration_list_controller.dart';
import '../features/scopes/presentation/scope_changes.dart';
import '../features/scopes/presentation/scope_create_controller.dart';
import '../features/scopes/presentation/scope_detail_controller.dart';
import '../features/scopes/presentation/scope_list_controller.dart';
import '../features/scopes/presentation/scope_owners_controller.dart';
import '../features/scopes/presentation/scope_sign_in_settings_controller.dart';
import '../features/scopes/presentation/scope_users_controller.dart';
import '../features/waiting_list/presentation/waiting_list_controller.dart';

/// Every provider that remembers something about the person signed in: their
/// listings and filters, the records they opened, their own profile, the
/// prompts they dismissed.
///
/// None of it is anybody else's business, and the next session on the same
/// device may be somebody else's — so the application root forgets all of it
/// the moment a session ends. Without this, the next person to sign in would
/// first be shown the previous one's scopes.
///
/// A provider that holds per-session state belongs here, and
/// `session_scoped_state_test.dart` fails until every stateful provider is
/// either listed or exempted there with its reason. An `autoDispose` provider
/// goes with the screen that watches it. `RestrictedSessionController` also
/// resets itself when the session ends, and is listed all the same.
///
/// A reset does not stop a request already in flight. A controller listed here
/// that writes an answer into its state after an `await` drops the answer when
/// it was asked for under an earlier build (`BuildEpoch`), so a late answer
/// never repopulates the reset state.
final List<ProviderOrFamily> sessionScopedProviders = <ProviderOrFamily>[
  dashboardControllerProvider,
  profileControllerProvider,
  twoFactorControllerProvider,
  emailVerificationControllerProvider,
  verificationBannerDismissedProvider,
  scopeListControllerProvider,
  scopeCreateControllerProvider,
  scopeDetailControllerProvider,
  scopeSuspendedProvider,
  scopeOwnersControllerProvider,
  scopeUsersControllerProvider,
  scopeSignInSettingsControllerProvider,
  pendingRegistrationListControllerProvider,
  scopeInvitationsControllerProvider,
  invitationListControllerProvider,
  sendInvitationsControllerProvider,
  waitingListControllerProvider,
  billingControllerProvider,
  myCustomerAccountIdProvider,
  myCustomerAccountProvider,
  customerAccountsControllerProvider,
  scopeAdminPickerControllerProvider,
  scopeMembersProvider,
  personListControllerProvider,
  personCreateControllerProvider,
  personDetailControllerProvider,
  applicationListControllerProvider,
  ownerNamesProvider,
  applicationCreateControllerProvider,
  applicationDetailControllerProvider,
  permissionListControllerProvider,
  permissionCreateControllerProvider,
  permissionDetailControllerProvider,
  googleUserListControllerProvider,
  googleUserDetailControllerProvider,
  erasureRequestListControllerProvider,
  auditLogControllerProvider,
  restrictedSessionControllerProvider,
  systemSettingsControllerProvider,
  signUpControllerProvider,
  // Holds no secret, only the flag that one is pending; resetting it also
  // drops the unload guard that follows it.
  pendingSecretProvider,
];
