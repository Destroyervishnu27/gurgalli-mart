import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../providers.dart';

/// Minimal Account tab: who is signed in, the delivery address, and sign
/// out. The full profile screen is built in a later slice of Phase 3.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final address = session.deliveryAddress;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              ListTile(
                leading: const Icon(Icons.phone_outlined),
                title: const Text('Mobile number'),
                subtitle: Text(session.user?.phone ?? ''),
              ),
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: const Text('Delivery address'),
                subtitle: Text(
                  address == null
                      ? ''
                      : [
                          address.line1,
                          if ((address.line2 ?? '').isNotEmpty) address.line2!,
                          address.city,
                          address.pincode,
                        ].join(', '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: session.changeDeliveryAddress,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'Sign out',
                icon: Icons.logout,
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: session.signOut,
              ),
            ],
          );
        },
      ),
    );
  }
}
