import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/logic/auth_provider.dart';

import 'package:go_router/go_router.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.soft,
            child: Icon(Icons.person, size: 36, color: AppColors.green),
          ),
          const SizedBox(height: 12),
          Text(
            auth.fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.green,
            ),
          ),
          Text(
            auth.user?.email ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 28),
          ListTile(
            leading: const Icon(
              Icons.location_on_outlined,
              color: AppColors.orange,
            ),
            title: const Text('Alamat Saya'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/addresses'),
          ),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: auth.signOut, child: const Text('Keluar')),
        ],
      ),
    );
  }
}
