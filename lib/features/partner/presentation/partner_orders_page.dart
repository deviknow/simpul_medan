import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/utils/status.dart';
import '../data/partner_repo.dart';

class PartnerOrdersPage extends StatefulWidget {
  const PartnerOrdersPage({super.key});
  @override
  State<PartnerOrdersPage> createState() => _PartnerOrdersPageState();
}

class _PartnerOrdersPageState extends State<PartnerOrdersPage> {
  late Future<List<Map<String, dynamic>>> _future = PartnerRepo.orders();
  bool _busy = false;

  void _reload() => setState(() => _future = PartnerRepo.orders());

  Future<void> _set(
    Map<String, dynamic> o,
    String status, {
    String? courier,
    String? tracking,
  }) async {
    setState(() => _busy = true);
    try {
      await PartnerRepo.updateOrder(
        o['id'],
        status,
        courier: courier,
        tracking: tracking,
      );
      if (mounted) showMsg(context, 'Status diperbarui');
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ship(Map<String, dynamic> o) async {
    final courier = TextEditingController(text: 'JNE');
    final resi = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Input pengiriman'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: courier,
              decoration: const InputDecoration(labelText: 'Kurir'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: resi,
              decoration: const InputDecoration(labelText: 'Nomor resi'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    final c = courier.text.trim(), r = resi.text.trim();
    courier.dispose();
    resi.dispose();
    if (ok != true) return;
    if (r.isEmpty) {
      if (mounted) showMsg(context, 'Nomor resi wajib diisi');
      return;
    }
    await _set(o, 'dikirim', courier: c, tracking: r);
  }

  Widget _action(Map<String, dynamic> o) {
    final st = o['status'], mode = o['mode'];
    String? label;
    VoidCallback? fn;
    if (st == 'menunggu') {
      label = 'Mulai Siapkan';
      fn = () => _set(o, 'disiapkan');
    } else if (st == 'disiapkan' && mode == 'direct') {
      label = 'Kirim & Input Resi';
      fn = () => _ship(o);
    } else if (st == 'disiapkan') {
      label = 'Serahkan ke Admin';
      fn = () => _set(o, 'diserahkan');
    }
    if (label == null) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(42)),
        onPressed: _busy ? null : fn,
        child: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError)
          return Center(child: Text('Gagal memuat\n${snap.error}'));
        final list = snap.data!;
        if (list.isEmpty) {
          return const Center(
            child: Text('Belum ada pesanan yang sudah dibayar'),
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _future;
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final o = list[i];
              final mode = o['mode'] as String;
              final items = List<Map<String, dynamic>>.from(o['items']);
              final to = o['ship_to'] as Map<String, dynamic>?;
              return Container(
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
                          storeOrderLabel(mode, o['status']),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.orange,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${tgl(o['created_at'])}  •  ${mode == 'direct' ? 'Pesanan biasa (kirim ke customer)' : 'Pasokan hampers (serahkan ke Admin)'}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                    const Divider(height: 18),
                    for (final it in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(child: Text(it['name'])),
                            Text(
                              'x${it['qty']}  ${rupiah((it['qty'] as int) * (it['price'] as int))}',
                            ),
                          ],
                        ),
                      ),
                    if (to != null) ...[
                      const Divider(height: 18),
                      Text(
                        'Kirim ke: ${to['recipient_name']} • ${to['phone']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '${to['street']}, ${to['city']}, ${to['province']}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                    if (o['tracking_number'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Kurir ${o['courier_name'] ?? '-'} • Resi ${o['tracking_number']}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    _action(o),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
