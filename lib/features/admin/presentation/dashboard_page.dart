import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../auth/logic/auth_provider.dart';

/// Placeholder dashboard Admin dan Mitra (diisi di tahap 6c dan 8).
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: Text('Dashboard ${auth.role}')),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Halo, ${auth.fullName}'),
          const SizedBox(height: 4),
          Text('Role: ${auth.role}'),
          const SizedBox(height: 16),
          SizedBox(
              width: 180,
              child: ElevatedButton(
                  onPressed: auth.signOut, child: const Text('Keluar'))),
        ]),
      ),
    );
  }
}