import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../router.dart';

/// At and above this width the menu sits beside the page; below it, the
/// menu is a drawer. One layout serves a browser window and a phone.
const wideLayoutWidth = 900.0;

const _sections = [
  (Routes.dashboard, 'Dashboard', Icons.dashboard_outlined),
  (Routes.catalogue, 'Catalogue', Icons.inventory_2_outlined),
  (Routes.categories, 'Categories', Icons.category_outlined),
  (Routes.orders, 'Orders', Icons.receipt_long_outlined),
  (Routes.inventory, 'Inventory', Icons.warehouse_outlined),
  (Routes.zones, 'Delivery Zones', Icons.map_outlined),
  (Routes.partners, 'Delivery Partners', Icons.delivery_dining_outlined),
  (Routes.users, 'Users', Icons.people_outline),
  (Routes.promotions, 'Promotions', Icons.local_offer_outlined),
  (Routes.analytics, 'Analytics', Icons.bar_chart_outlined),
  (Routes.settings, 'Settings', Icons.settings_outlined),
];

/// The frame around every section (Requirements doc, Admin wireframe 2):
/// the menu, and the page chosen from it.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.child});

  /// The current route, for highlighting its section in the menu.
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = MediaQuery.sizeOf(context).width >= wideLayoutWidth;
    final menu = _Menu(location: location, closeOnTap: !wide);

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(width: 248, child: menu),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Gurgalli Admin')),
      drawer: Drawer(child: SafeArea(child: menu)),
      body: child,
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.location, required this.closeOnTap});

  final String location;

  /// In a drawer, choosing a section closes it.
  final bool closeOnTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Text('GURGALLI ADMIN', style: textTheme.titleMedium),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              children: [
                for (final (route, label, icon) in _sections)
                  ListTile(
                    leading: Icon(icon),
                    title: Text(label),
                    selected: location.startsWith(route),
                    selectedTileColor: AppColors.primaryLight,
                    onTap: () {
                      if (closeOnTap) Navigator.of(context).pop();
                      context.go(route);
                    },
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            subtitle: session.email == null
                ? null
                : Text(session.email!, overflow: TextOverflow.ellipsis),
            onTap: session.signOut,
          ),
        ],
      ),
    );
  }
}
