import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart' show OtpRequest;

import 'features/account/account_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/otp_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/auth/wrong_app_screen.dart';
import 'features/business/business_details_screen.dart';
import 'features/business/pending_approval_screen.dart';
import 'features/cart/cart_screen.dart';
import 'features/catalogue/categories_screen.dart';
import 'features/catalogue/product_detail_screen.dart';
import 'features/catalogue/product_list_screen.dart';
import 'features/checkout/checkout_screen.dart';
import 'features/checkout/fulfilment_screen.dart';
import 'features/checkout/order_confirmed_screen.dart';
import 'features/home/home_screen.dart';
import 'features/location/out_of_service_screen.dart';
import 'features/location/set_location_screen.dart';
import 'features/offers/offers_screen.dart';
import 'features/orders/order_detail_screen.dart';
import 'features/orders/orders_screen.dart';
import 'features/search/search_screen.dart';
import 'features/shell/main_shell.dart';
import 'location/location_service.dart';
import 'session/session_controller.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const otp = '/otp';
  static const wrongApp = '/wrong-app';
  static const businessDetails = '/business-details';
  static const pendingApproval = '/pending-approval';
  static const location = '/location';
  static const outOfService = '/out-of-service';

  // The five bottom-navigation tabs.
  static const home = '/home';
  static const categories = '/categories';
  static const cart = '/cart';
  static const orders = '/orders';
  static const account = '/account';

  static const deals = '/products/deals';
  static const fulfilment = '/checkout/fulfilment';
  static const checkout = '/checkout';
  static const search = '/search';
  static const offers = '/offers';

  static String orderConfirmed(String orderId) => '/order-confirmed/$orderId';

  static String order(String orderId) => '/order/$orderId';

  /// The Categories tab with [categoryId] selected in the rail.
  static String categoriesFor(String categoryId) =>
      '$categories?category=$categoryId';

  static String subCategory(String subCategoryId, String title) =>
      '/products/sub/$subCategoryId?title=${Uri.encodeQueryComponent(title)}';

  static String product(String productId) => '/product/$productId';
}

/// Whether [location] is one of the shopping screens, which need a signed-in
/// shopper with a serviceable delivery address.
bool _isShoppingRoute(String location) =>
    const {
      Routes.home,
      Routes.categories,
      Routes.cart,
      Routes.orders,
      Routes.account,
    }.contains(location) ||
    location.startsWith('/product') ||
    location.startsWith('/checkout') ||
    location.startsWith('/order-confirmed') ||
    location.startsWith('/order/') ||
    location == Routes.search ||
    location == Routes.offers;

/// Where each session state is allowed to be, and where it is sent if it is
/// somewhere else. This is the onboarding flow from the Requirements doc
/// (sections 20.1 and 20.3): Splash, Login, OTP, then for a wholesaler
/// Business Details and Pending Approval, then Set Delivery Location, Home.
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
    SessionStatus.needsBusinessDetails => keepOrGo({
      Routes.businessDetails,
    }, Routes.businessDetails),
    SessionStatus.awaitingApproval => keepOrGo({
      Routes.pendingApproval,
    }, Routes.pendingApproval),
    SessionStatus.needsLocation => keepOrGo({
      Routes.location,
      Routes.outOfService,
    }, Routes.location),
    SessionStatus.ready => _isShoppingRoute(location) ? null : Routes.home,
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
      path: Routes.businessDetails,
      builder: (context, state) => const BusinessDetailsScreen(),
    ),
    GoRoute(
      path: Routes.pendingApproval,
      builder: (context, state) => const PendingApprovalScreen(),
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
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          MainShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.home,
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.categories,
              builder: (context, state) => CategoriesScreen(
                categoryId: state.uri.queryParameters['category'],
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.cart,
              builder: (context, state) => const CartScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.orders,
              builder: (context, state) => const OrdersScreen(),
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
      path: Routes.deals,
      builder: (context, state) => const ProductListScreen.deals(),
    ),
    GoRoute(
      path: '/products/sub/:subCategoryId',
      builder: (context, state) => ProductListScreen.subCategory(
        subCategoryId: state.pathParameters['subCategoryId']!,
        title: state.uri.queryParameters['title'] ?? 'Products',
      ),
    ),
    GoRoute(
      path: Routes.fulfilment,
      builder: (context, state) => const FulfilmentScreen(),
    ),
    GoRoute(
      path: Routes.checkout,
      builder: (context, state) => const CheckoutScreen(),
    ),
    GoRoute(
      path: '/order-confirmed/:orderId',
      builder: (context, state) =>
          OrderConfirmedScreen(orderId: state.pathParameters['orderId']!),
    ),
    GoRoute(
      path: '/order/:orderId',
      builder: (context, state) =>
          OrderDetailScreen(orderId: state.pathParameters['orderId']!),
    ),
    GoRoute(
      path: Routes.search,
      builder: (context, state) => const SearchScreen(),
    ),
    GoRoute(
      path: Routes.offers,
      builder: (context, state) => const OffersScreen(),
    ),
    GoRoute(
      path: '/product/:productId',
      builder: (context, state) =>
          ProductDetailScreen(productId: state.pathParameters['productId']!),
    ),
  ],
);
