import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../data/partner_repo.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

class PartnerOverviewPage extends StatefulWidget {
  const PartnerOverviewPage({super.key});
  @override
  State<PartnerOverviewPage> createState() => _PartnerOverviewPageState();
}

class _PartnerOverviewPageState extends State<PartnerOverviewPage> {
  late final Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() async {
    final store = await PartnerRepo.myStore();
    if (store == null) return {'store': null};
    final orders = await PartnerRepo.orders();
    final prods = await Supabase.instance.client
        .from('products')
        .select('id,is_active,stock')
        .eq('store_id', store['id']);
    int revenue = 0;
    for (final o in orders) {
      for (final i in List<Map<String, dynamic>>.from(o['items'])) {
        revenue += (i['qty'] as int) * (i['price'] as int);
      }
    }
    return {
      'store': store,
      'new': orders.where((o) => o['status'] == 'menunggu').length,
      'total': orders.length,
      'revenue': revenue,
      'active': prods.where((p) => p['is_active'] == true).length,
      'low': prods.where((p) => (p['stock'] as int) <= 5).length,
    };
  }

  Widget _stat(String label, String value, IconData icon) => Container(
    width: 170,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.orange),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.green,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Gagal memuat\n${snap.error}'));
        }
        final d = snap.data!;
        final s = d['store'] as Map<String, dynamic>?;
        if (s == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Akunmu belum terhubung ke toko. Hubungi Admin.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              s['name'],
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.green,
              ),
            ),
            const SizedBox(height: 8),
            if (s['status'] != 'approved')
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Status toko: ${s['status']}. Toko baru tampil dan bisa menambah produk setelah disetujui Admin.',
                ),
              ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _stat(
                  'Pesanan baru',
                  '${d['new']}',
                  Icons.notifications_active_outlined,
                ),
                _stat(
                  'Total pesanan',
                  '${d['total']}',
                  Icons.receipt_long_outlined,
                ),
                _stat(
                  'Pendapatan kotor',
                  rupiah(d['revenue']),
                  Icons.payments_outlined,
                ),
                _stat(
                  'Produk aktif',
                  '${d['active']}',
                  Icons.inventory_2_outlined,
                ),
                _stat(
                  'Stok menipis (≤5)',
                  '${d['low']}',
                  Icons.warning_amber_outlined,
                ),
                _stat(
                  'Rating toko',
                  (s['rating_avg'] as num).toStringAsFixed(1),
                  Icons.star_outline,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
