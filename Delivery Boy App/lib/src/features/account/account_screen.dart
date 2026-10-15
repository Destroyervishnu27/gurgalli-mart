import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../kyc/kyc_screen.dart';

/// The national emergency number.
const emergencyNumber = '112';

/// The partner's own details, help, and sign-out. The details were checked
/// by an admin and cannot be changed from the app.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final supportPhone = ref.watch(supportPhoneProvider).value;
    final textTheme = Theme.of(context).textTheme;

    Future<void> call(String number) async {
      final opened = await ref.read(launcherProvider)(
        Uri(scheme: 'tel', path: number),
      );
      if (!opened) showMessage(ref, 'Call $number');
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final partner = session.partner;
          if (partner == null) return const SizedBox.shrink();
          final vehicle = [
            vehicleTypes[partner.vehicleType] ?? partner.vehicleType ?? '',
            partner.vehicleNumber ?? '',
          ].where((part) => part.isNotEmpty).join(' • ');
          final bank = partner.bank;

          return ListView(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.all(AppSpacing.lg),
                leading: const CircleAvatar(
                  radius: 28,
                  child: Icon(Icons.person, size: 32),
                ),
                title: Text(partner.name, style: textTheme.titleLarge),
                subtitle: Text(partner.phone),
                trailing: const Chip(
                  label: Text('Approved'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.two_wheeler_outlined),
                title: const Text('Vehicle'),
                subtitle: Text(vehicle),
              ),
              ListTile(
                leading: const Icon(Icons.task_alt_outlined),
                title: const Text('Deliveries completed'),
                trailing: Text(
                  '${partner.deliveredCount}',
                  style: textTheme.titleMedium,
                ),
              ),
              if (bank != null)
                ListTile(
                  leading: const Icon(Icons.account_balance_outlined),
                  title: const Text('Bank account'),
                  subtitle: Text('${bank.maskedAccountNumber} • ${bank.ifsc}'),
                ),
              const Divider(height: 1),
              if (supportPhone != null)
                ListTile(
                  leading: const Icon(Icons.support_agent_outlined),
                  title: const Text('Call support'),
                  subtitle: Text(supportPhone),
                  onTap: () => call(supportPhone),
                ),
              ListTile(
                leading: const Icon(
                  Icons.emergency_outlined,
                  color: AppColors.error,
                ),
                title: const Text('Emergency SOS'),
                subtitle: const Text('Call $emergencyNumber'),
                onTap: () => call(emergencyNumber),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: session.signOut,
              ),
            ],
          );
        },
      ),
    );
  }
}
