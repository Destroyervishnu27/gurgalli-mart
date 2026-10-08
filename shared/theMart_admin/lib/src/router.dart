import 'package:go_router/go_router.dart';

import 'features/analytics/analytics_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/not_admin_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/catalogue/catalogue_screen.dart';
import 'features/catalogue/product_form_screen.dart';
import 'features/categories/categories_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/inventory/inventory_screen.dart';
import 'features/orders/orders_screen.dart';
import 'features/partners/partners_screen.dart';
import 'features/promotions/promotions_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/admin_shell.dart';
import 'features/users/users_screen.dart';
import 'features/zones/zones_screen.dart';
import 'session/admin_session.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const notAdmin = '/not-admin';

  // The sections in the side menu.
  static const dashboard = '/dashboard';
  static const catalogue = '/catalogue';
  static const categories = '/categories';
  static const orders = '/orders';
  static const inventory = '/inventory';
  static const zones = '/zones';
  static const partners = '/partners';
  static const users = '/users';
  static const promotions = '/promotions';
  static const analytics = '/analytics';
  static const settings = '/settings';

  static const newProduct = '/catalogue/new';

  static String editProduct(String productId) => '/catalogue/edit/$productId';
}

/// Only a signed-in admin gets past the login screens.
String? _redirect(AdminSessionStatus status, String location) {
  const outside = {Routes.splash, Routes.login, Routes.notAdmin};
  return switch (status) {
    AdminSessionStatus.loading =>
      location == Routes.splash ? null : Routes.splash,
    AdminSessionStatus.signedOut =>
      location == Routes.login ? null : Routes.login,
    AdminSessionStatus.notAdmin =>
      location == Routes.notAdmin ? null : Routes.notAdmin,
    AdminSessionStatus.ready =>
      outside.contains(location) ? Routes.dashboard : null,
  };
}

GoRouter buildRouter(AdminSession session) => GoRouter(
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
      path: Routes.notAdmin,
      builder: (context, state) => const NotAdminScreen(),
    ),
    ShellRoute(
      builder: (context, state, child) =>
          AdminShell(location: state.matchedLocation, child: child),
      routes: [
        GoRoute(
          path: Routes.dashboard,
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: Routes.catalogue,
          builder: (context, state) => const CatalogueScreen(),
        ),
        GoRoute(
          path: Routes.newProduct,
          builder: (context, state) => const ProductFormScreen(),
        ),
        GoRoute(
          path: '/catalogue/edit/:productId',
          builder: (context, state) =>
              ProductFormScreen(productId: state.pathParameters['productId']),
        ),
        GoRoute(
          path: Routes.categories,
          builder: (context, state) => const CategoriesScreen(),
        ),
        GoRoute(
          path: Routes.orders,
          builder: (context, state) => const OrdersScreen(),
        ),
        GoRoute(
          path: Routes.inventory,
          builder: (context, state) => const InventoryScreen(),
        ),
        GoRoute(
          path: Routes.zones,
          builder: (context, state) => const ZonesScreen(),
        ),
        GoRoute(
          path: Routes.partners,
          builder: (context, state) => const PartnersScreen(),
        ),
        GoRoute(
          path: Routes.users,
          builder: (context, state) => const UsersScreen(),
        ),
        GoRoute(
          path: Routes.promotions,
          builder: (context, state) => const PromotionsScreen(),
        ),
        GoRoute(
          path: Routes.analytics,
          builder: (context, state) => const AnalyticsScreen(),
        ),
        GoRoute(
          path: Routes.settings,
          builder: (context, state) => const SettingsScreen(),
        ),
      ],
    ),
  ],
);
