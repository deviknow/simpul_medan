import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/order_widgets.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _future = _load();
  String _tab = 'bayar';

  static const _tabs = {
    'bayar': 'Belum Bayar',
    'kemas': 'Dikemas',
    'kirim': 'Dikirim',
    'selesai': 'Selesai',
    'batal': 'Dibatalkan',
  };

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      await _db.rpc('expire_unpaid_orders');
    } catch (_) {}
    final d = await _db
        .from('orders')
        .select(
          'id,order_number,status,grand_total,created_at,expires_at,store_orders(mode,status),order_hampers(status),order_items(product_name,quantity)',
        )
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(d);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  String _tabOf(Map<String, dynamic> o) {
    switch (o['status']) {
      case 'menunggu_pembayaran':
        return 'bayar';
      case 'dibatalkan':
      case 'kedaluwarsa':
        return 'batal';
      case 'selesai':
        return 'selesai';
    }
    final so = List<Map<String, dynamic>>.from(o['store_orders'] ?? []);
    final oh = List<Map<String, dynamic>>.from(o['order_hampers'] ?? []);
    final inTransit =
        so.any((s) => s['mode'] == 'direct' && s['status'] == 'dikirim') ||
        oh.any((h) => h['status'] == 'dikirim');
    return inTransit ? 'kirim' : 'kemas';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pesanan Saya')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Gagal memuat pesanan\n${snap.error}'));
          }
          final all = snap.data!;
          int count(String t) => all.where((o) => _tabOf(o) == t).length;
          final list = all.where((o) => _tabOf(o) == _tab).toList();
          return Column(
            children: [
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  children: [
                    for (final e in _tabs.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            count(e.key) > 0
                                ? '${e.value} (${count(e.key)})'
                                : e.value,
                          ),
                          selected: _tab == e.key,
                          selectedColor: AppColors.green,
                          labelStyle: TextStyle(
                            color: _tab == e.key
                                ? Colors.white
                                : AppColors.green,
                          ),
                          onSelected: (_) => setState(() => _tab = e.key),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: list.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 120),
                            Center(child: Text('Belum ada pesanan di tab ini')),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: list.length,
                          itemBuilder: (_, i) => _card(list[i]),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _card(Map<String, dynamic> o) {
    final items = List<Map<String, dynamic>>.from(o['order_items'] ?? []);
    final first = items.isEmpty ? '-' : items.first['product_name'];
    final more = items.length > 1 ? ' +${items.length - 1} produk lain' : '';
    final t = _tabOf(o);
    final hasHamper = (o['order_hampers'] as List?)?.isNotEmpty ?? false;
    return GestureDetector(
      onTap: () async {
        await context.push('/orders/${o['id']}');
        _refresh();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (hasHamper)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.card_giftcard,
                      size: 18,
                      color: AppColors.orange,
                    ),
                  ),
                Expanded(
                  child: Text(
                    o['order_number'],
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.green,
                    ),
                  ),
                ),
                Text(
                  _tabs[t]!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
            Text(
              tgl(o['created_at']),
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
            const Divider(height: 18),
            Text('$first$more'),
            const SizedBox(height: 6),
            Row(
              children: [
                const Text('Total  ', style: TextStyle(color: AppColors.muted)),
                Text(
                  rupiah(o['grand_total']),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
            if (t == 'bayar') ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Countdown(
                      expiresAt: o['expires_at'],
                      onExpired: _refresh,
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(100, 38),
                    ),
                    onPressed: () async {
                      await context.push('/payment/${o['id']}');
                      _refresh();
                    },
                    child: const Text('Bayar'),
                  ),
                ],
              ),
            ],
            if (t == 'selesai' || t == 'batal')
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      if (t == 'selesai')
                        ReviewButton(orderId: o['id'], onDone: _refresh),
                      BuyAgainButton(orderId: o['id']),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
