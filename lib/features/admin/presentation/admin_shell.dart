import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/logic/auth_provider.dart';
import '../../notifications/presentation/notifications_page.dart';
import 'admin_applications_page.dart';
import 'admin_banners_page.dart';
import 'admin_boxes_page.dart';
import 'admin_categories_page.dart';
import 'admin_hampers_page.dart';
import 'admin_orders_page.dart';
import 'admin_products_page.dart';
import 'admin_reports_page.dart';
import 'admin_templates_page.dart';
import 'admin_users_page.dart';
import 'admin_vouchers_page.dart';
import '../../../core/theme/app_theme.dart';
import 'live_reload.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> with LiveReload<AdminShell> {
  @override
  List<String> get liveTables => ['stores'];
  @override
  void liveRefresh() => _countPending();
  int _i = 0;
  int _pending = 0;

  static const _labels = [
    'Laporan',
    'Pengajuan Mitra',
    'Konsolidasi Hampers',
    'Transaksi',
    'Produk',
    'Pengguna',
    'Kategori',
    'Voucher',
    'Banner',
    'Kotak Hampers',
    'Template Hampers',
    'Notifikasi',
  ];
  static const _icons = [
    Icons.bar_chart_outlined,
    Icons.storefront_outlined,
    Icons.card_giftcard_outlined,
    Icons.receipt_long_outlined,
    Icons.inventory_2_outlined,
    Icons.people_outline,
    Icons.category_outlined,
    Icons.confirmation_number_outlined,
    Icons.image_outlined,
    Icons.takeout_dining_outlined,
    Icons.auto_awesome_outlined,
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

  Widget _icon(int k) => k == 1
      ? Badge(
          isLabelVisible: _pending > 0,
          label: Text('$_pending'),
          child: Icon(_icons[k]),
        )
      : Icon(_icons[k]);

  Widget _page() => switch (_i) {
    0 => const AdminReportsPage(),
    1 => AdminApplicationsPage(onChanged: _countPending),
    2 => const AdminHampersPage(),
    3 => const AdminOrdersPage(),
    4 => const AdminProductsPage(),
    5 => const AdminUsersPage(),
    6 => const AdminCategoriesPage(),
    7 => const AdminVouchersPage(),
    8 => const AdminBannersPage(),
    9 => const AdminBoxesPage(),
    10 => const AdminTemplatesPage(),
    _ => const NotificationsPage(),
  };

  Widget _nav(bool inDrawer) => ListView(
    children: [
      const Padding(
        padding: EdgeInsets.all(20),
        child: Text(
          'Simpul Medan Admin',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.green,
          ),
        ),
      ),
      for (var k = 0; k < _labels.length; k++)
        ListTile(
          leading: _icon(k),
          title: Text(_labels[k]),
          selected: _i == k,
          selectedColor: AppColors.green,
          selectedTileColor: AppColors.soft,
          onTap: () {
            setState(() => _i = k);
            if (inDrawer) Navigator.pop(context);
          },
        ),
    ],
  );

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
      drawer: wide ? null : Drawer(child: SafeArea(child: _nav(true))),
      body: wide
          ? Row(
              children: [
                SizedBox(
                  width: 240,
                  child: Material(color: Colors.white, child: _nav(false)),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}
