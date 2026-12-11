import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/logic/auth_provider.dart';
import '../../notifications/presentation/notifications_page.dart';
import 'partner_orders_page.dart';
import 'partner_overview_page.dart';
import 'partner_products_page.dart';
import 'partner_reviews_page.dart';
import 'store_profile_page.dart';

class PartnerShell extends StatefulWidget {
  const PartnerShell({super.key});
  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  int _i = 0;
  static const _labels = [
    'Ringkasan',
    'Produk',
    'Pesanan',
    'Ulasan',
    'Notifikasi',
    'Toko',
  ];
  static const _icons = [
    Icons.dashboard_outlined,
    Icons.inventory_2_outlined,
    Icons.receipt_long_outlined,
    Icons.reviews_outlined,
    Icons.notifications_outlined,
    Icons.storefront_outlined,
  ];

  Widget _page() => switch (_i) {
    0 => const PartnerOverviewPage(),
    1 => const PartnerProductsPage(),
    2 => const PartnerOrdersPage(),
    3 => const PartnerReviewsPage(),
    4 => const NotificationsPage(),
    _ => const StoreProfilePage(),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 800;
    final body = KeyedSubtree(key: ValueKey(_i), child: _page());
    return Scaffold(
      appBar: AppBar(
        title: Text('Mitra · ${_labels[_i]}'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: context.read<AuthProvider>().signOut,
          ),
        ],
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
                        icon: Icon(_icons[k]),
                        label: Text(_labels[k]),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _i,
              onDestinationSelected: (i) => setState(() => _i = i),
              destinations: [
                for (var k = 0; k < _labels.length; k++)
                  NavigationDestination(
                    icon: Icon(_icons[k]),
                    label: _labels[k],
                  ),
              ],
            ),
    );
  }
}
