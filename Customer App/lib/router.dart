import 'package:go_router/go_router.dart';

import 'features/auth/login_screen.dart';
import 'features/auth/otp_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/auth/wrong_app_screen.dart';
import 'features/home/home_screen.dart';
import 'features/location/out_of_service_screen.dart';
import 'features/location/set_location_screen.dart';
import 'location/location_service.dart';
import 'session/session_controller.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const otp = '/otp';
  static const wrongApp = '/wrong-app';
  static const location = '/location';
  static const outOfService = '/out-of-service';
  static const home = '/home';
}

/// Where each session state is allowed to be, and where it is sent if it is
/// somewhere else. This is the onboarding flow from the Requirements doc
/// (section 20.1): Splash, Login, OTP, Set Delivery Location, Home.
String? _redirect(SessionStatus status, String location) {
  String? keepOrGo(Set<String> allowed, String fallback) =>
      allowed.contains(location) ? null : fallback;

  return switch (status) {
    SessionStatus.loading ||
    SessionStatus.failed => keepOrGo({Routes.splash}, Routes.splash),
    SessionStatus.signedOut => keepOrGo({
      Routes.login,
      Routes.otp,
    }, Routes.login),
    SessionStatus.wrongAccountType => keepOrGo({
      Routes.wrongApp,
    }, Routes.wrongApp),
    SessionStatus.needsLocation => keepOrGo({
      Routes.location,
      Routes.outOfService,
    }, Routes.location),
    SessionStatus.ready => keepOrGo({Routes.home}, Routes.home),
  };
}

GoRouter buildRouter(SessionController session) => GoRouter(
  initialLocation: Routes.splash,
  refreshListenable: session,
  redirect: (context, state) =>
      _redirect(session.status, state.matchedLocation),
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
    GoRoute(
      path: Routes.wrongApp,
      builder: (context, state) => const WrongAppScreen(),
    ),
    GoRoute(
      path: Routes.location,
      builder: (context, state) => const SetLocationScreen(),
    ),
    GoRoute(
      path: Routes.outOfService,
      redirect: (context, state) =>
          state.extra is MapPoint ? null : Routes.location,
      builder: (context, state) =>
          OutOfServiceScreen(point: state.extra! as MapPoint),
    ),
    GoRoute(path: Routes.home, builder: (context, state) => const HomeScreen()),
  ],
);
