import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'features/account/account_screen.dart';
import 'features/auth/auth_screens.dart';
import 'features/auth/splash_screen.dart';
import 'features/delivery/active_delivery_screen.dart';
import 'features/delivery/incoming_order_screen.dart';
import 'features/earnings/earnings_screen.dart';
import 'features/home/duty_home_screen.dart';
import 'features/kyc/kyc_screen.dart';
import 'features/kyc/pending_approval_screen.dart';
import 'features/orders/my_deliveries_screen.dart';
import 'features/shell/main_shell.dart';
import 'session/session_controller.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const otp = '/otp';
  static const kyc = '/kyc';
  static const pendingApproval = '/pending-approval';

  // The four bottom-navigation tabs.
  static const home = '/home';
  static const orders = '/orders';
  static const earnings = '/earnings';
  static const account = '/account';

  /// An order on offer: accept or reject.
  static const offer = '/offer';

  /// The delivery under way.
  static const delivery = '/delivery';
}

const _tabs = {Routes.home, Routes.orders, Routes.earnings, Routes.account};

/// Where each session state is allowed to be, and where it is sent if it is
/// somewhere else. This is the journey in the Requirements doc, section
/// 20.4: Login, OTP, KYC, Pending Approval, then Duty Home. An order on
/// offer takes over the screen until it is answered.
String? _redirect(SessionController session, String location) {
  String? keepOrGo(Set<String> allowed, String fallback) =>
      allowed.contains(location) ? null : fallback;

  switch (session.status) {
    case SessionStatus.loading || SessionStatus.failed:
      return keepOrGo({Routes.splash}, Routes.splash);
    case SessionStatus.signedOut:
      return keepOrGo({Routes.login, Routes.otp}, Routes.login);
    case SessionStatus.needsKyc:
      return keepOrGo({Routes.kyc}, Routes.kyc);
    case SessionStatus.awaitingApproval:
      return keepOrGo({Routes.pendingApproval}, Routes.pendingApproval);
    case SessionStatus.ready:
      final open = session.openDelivery;
      if (open?.status == DeliveryStatus.assigned) {
        return keepOrGo({Routes.offer}, Routes.offer);
      }
      final underWay = open != null;
      if (location == Routes.offer) {
        return underWay ? Routes.delivery : Routes.home;
      }
      if (location == Routes.delivery) return underWay ? null : Routes.home;
      return keepOrGo(_tabs, Routes.home);
  }
}

GoRouter buildRouter(SessionController session) => GoRouter(
  initialLocation: Routes.splash,
  refreshListenable: session,
  redirect: (context, state) => _redirect(session, state.matchedLocation),
  routes: [
    GoRoute(
      path: Routes.splash,
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: Routes.login,
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: Routes.otp,
      redirect: (context, state) =>
          state.extra is OtpRequest ? null : Routes.login,
      builder: (context, state) =>
          OtpScreen(request: state.extra! as OtpRequest),
    ),
    GoRoute(path: Routes.kyc, builder: (context, state) => const KycScreen()),
    GoRoute(
      path: Routes.pendingApproval,
      builder: (context, state) => const PendingApprovalScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          MainShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.home,
              builder: (context, state) => const DutyHomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.orders,
              builder: (context, state) => const MyDeliveriesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.earnings,
              builder: (context, state) => const EarningsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.account,
              builder: (context, state) => const AccountScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: Routes.offer,
      builder: (context, state) => const IncomingOrderScreen(),
    ),
    GoRoute(
      path: Routes.delivery,
      builder: (context, state) => const ActiveDeliveryScreen(),
    ),
  ],
);
