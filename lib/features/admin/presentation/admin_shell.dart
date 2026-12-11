import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/logic/auth_provider.dart';
import '../../notifications/presentation/notifications_page.dart';
import 'admin_applications_page.dart';
import 'admin_hampers_page.dart';
import 'admin_orders_page.dart';
import 'admin_products_page.dart';
import 'admin_users_page.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _i = 0;
  int _pending = 0;

  static const _labels = [
    'Pengajuan Mitra',
    'Konsolidasi Hampers',
    'Transaksi',
    'Produk',
    'Pengguna',
    'Notifikasi',
  ];
  static const _icons = [
    Icons.storefront_outlined,
    Icons.card_giftcard_outlined,
    Icons.receipt_long_outlined,
    Icons.inventory_2_outlined,
    Icons.people_outline,
    Icons.notifications_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _countPending();
  }

  Future<void> _countPending() async {
    try {
      final d = await Supabase.instance.client
          .from('stores')
          .select('id')
          .eq('status', 'pending');
      if (mounted) setState(() => _pending = d.length);
    } catch (_) {}
  }

  Widget _icon(int k) => k == 0
      ? Badge(
          isLabelVisible: _pending > 0,
          label: Text('$_pending'),
          child: Icon(_icons[k]),
        )
      : Icon(_icons[k]);

  Widget _page() => switch (_i) {
    0 => AdminApplicationsPage(onChanged: _countPending),
    1 => const AdminHampersPage(),
    2 => const AdminOrdersPage(),
    3 => const AdminProductsPage(),
    4 => const AdminUsersPage(),
    _ => const NotificationsPage(),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 800;
    final body = KeyedSubtree(key: ValueKey(_i), child: _page());
    return Scaffold(
      appBar: AppBar(
        title: Text('Admin · ${_labels[_i]}'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: context.read<AuthProvider>().signOut,
          ),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Simpul Medan Admin',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    for (var k = 0; k < _labels.length; k++)
                      ListTile(
                        leading: _icon(k),
                        title: Text(_labels[k]),
                        selected: _i == k,
                        onTap: () {
                          setState(() => _i = k);
                          Navigator.pop(context);
                        },
                      ),
                  ],
                ),
              ),
            ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _i,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (i) => setState(() => _i = i),
                  destinations: [
                    for (var k = 0; k < _labels.length; k++)
                      NavigationRailDestination(
                        icon: _icon(k),
                        label: Text(_labels[k]),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}
