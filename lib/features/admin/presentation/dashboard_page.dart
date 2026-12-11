import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/logic/auth_provider.dart';
import '../../partner/data/partner_repo.dart';
import '../../partner/presentation/partner_shell.dart';
import '../../partner/presentation/partner_status_page.dart';
import 'admin_shell.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Future<Map<String, dynamic>?>? _store;

  Future<void> _refresh() async {
    setState(() => _store = PartnerRepo.myStore());
    await _store;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.role == 'admin') return const AdminShell();
    _store ??= PartnerRepo.myStore();
    return FutureBuilder<Map<String, dynamic>?>(
      future: _store,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final s = snap.data;
        if (snap.hasError || s == null || s['status'] != 'approved') {
          return PartnerStatusPage(store: s, onRefresh: _refresh);
        }
        return const PartnerShell();
      },
    );
  }
}
