import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/utils/status.dart';

class AdminHampersPage extends StatefulWidget {
  const AdminHampersPage({super.key});
  @override
  State<AdminHampersPage> createState() => _AdminHampersPageState();
}

class _AdminHampersPageState extends State<AdminHampersPage> with LiveReload<AdminHampersPage> {
  @override
  List<String> get liveTables => ['order_hampers', 'store_orders', 'shipments', 'orders'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  bool _done = false, _busy = false;
  late Future<List<Map<String, dynamic>>> _future = _load();

  static const _stages = [
    'Pengumpulan',
    'Lengkap',
    'Dikemas',
    'Pengantaran',
    'Diterima',
  ];
  static const _stageOf = {
    'menunggu_produk': 0,
    'produk_lengkap': 1,
    'dikemas': 2,
    'dikirim': 3,
    'diterima': 4,
  };

  Future<List<Map<String, dynamic>>> _load() async {
    final d = await _db
        .from('order_hampers')
        .select(
          'id,status,box_name,message,created_at,orders(order_number,status,ship_to),'
          'store_orders!order_hamper_id(id,status,stores(name),order_items(product_name,quantity)),'
          'shipments!order_hamper_id(id,status,courier_name,tracking_number)',
        )
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(d).where((h) {
      final st = h['orders']?['status'];
      return st == 'dibayar' || st == 'diproses' || st == 'selesai';
    }).toList();
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _rpc(String fn, Map<String, dynamic> p, String ok) async {
    setState(() => _busy = true);
    try {
      await _db.rpc(fn, params: p);
      if (mounted) showMsg(context, ok);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handToCourier(Map<String, dynamic> h) async {
    final courier = TextEditingController(text: 'JNE');
    final resi = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Serahkan ke kurir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Isi data setelah paket benar-benar diserahkan ke kurir. Customer akan diberi tahu bahwa pesanannya dalam pengantaran.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: courier,
              decoration: const InputDecoration(labelText: 'Nama kurir'),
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
            style: ElevatedButton.styleFrom(minimumSize: const Size(130, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Serahkan'),
          ),
        ],
      ),
    );
    final c = courier.text.trim(), r = resi.text.trim();
    if (ok != true) return;
    if (r.isEmpty) {
      if (mounted) showMsg(context, 'Nomor resi wajib diisi');
      return;
    }
    await _rpc('admin_update_hamper', {
      'p_id': h['id'],
      'p_status': 'dikirim',
      'p_courier': c,
      'p_tracking': r,
    }, 'Hampers diserahkan ke kurir, customer sudah diberi tahu');
  }

  Map<String, dynamic>? _one(dynamic s) {
    if (s is List) return s.isEmpty ? null : Map<String, dynamic>.from(s.first);
    return s == null ? null : Map<String, dynamic>.from(s);
  }

  Widget _stepper(int cur) => Row(
    children: [
      for (var i = 0; i < _stages.length; i++)
        Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i == 0
                          ? Colors.transparent
                          : (i <= cur
                                ? AppColors.green
                                : const Color(0xFFE0DACF)),
                    ),
                  ),
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: i < cur
                        ? AppColors.green
                        : (i == cur
                              ? AppColors.orange
                              : const Color(0xFFE0DACF)),
                    child: i < cur
                        ? const Icon(Icons.check, size: 13, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: i == cur ? Colors.white : AppColors.muted,
                            ),
                          ),
                  ),
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i == _stages.length - 1
                          ? Colors.transparent
                          : (i < cur
                                ? AppColors.green
                                : const Color(0xFFE0DACF)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _stages[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: i == cur ? FontWeight.w800 : FontWeight.w400,
                  color: i == cur ? AppColors.green : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _next(
    Map<String, dynamic> h,
    int received,
    int total,
    Map<String, dynamic>? sh,
  ) {
    final st = h['status'] as String;
    String text;
    Widget? action;
    Color bg = AppColors.cream;
    switch (st) {
      case 'menunggu_produk':
        text =
            'Menunggu semua toko menyerahkan produk ($received/$total sudah diterima). Tekan "Terima" pada tiap toko setelah barang fisiknya sampai dan sudah dicek.';
      case 'produk_lengkap':
        text = 'Semua produk sudah terkumpul. Kemas hampers, lalu tekan "Kirim Hampers" untuk memberi tahu customer bahwa pesanannya sedang dikirim.';
        action = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _rpc('admin_update_hamper', {
                      'p_id': h['id'],
                      'p_status': 'dikemas',
                    }, 'Hampers mulai dikemas'),
              child: const Text('Mulai Kemas'),
            ),
            ElevatedButton(
              onPressed: _busy ? null : () => _handToCourier(h),
              child: const Text('Kirim Hampers'),
            ),
          ],
        );
      case 'dikemas':
        text = 'Hampers sedang dikemas. Setelah paket diserahkan ke kurir, tekan "Kirim Hampers" agar customer tahu pesanannya sedang dikirim.';
        action = ElevatedButton(
          onPressed: _busy ? null : () => _handToCourier(h),
          child: const Text('Kirim Hampers'),
        );
      case 'dikirim':
        bg = const Color(0xFFE0EBDD);
        text =
            'Dalam pengantaran. Diserahkan ke ${sh?['courier_name'] ?? '-'}, resi ${sh?['tracking_number'] ?? '-'}. Menunggu customer menekan "Pesanan Diterima".';
      default:
        bg = const Color(0xFFE0EBDD);
        text = 'Hampers sudah diterima customer. Selesai.';
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Langkah berikutnya',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.orange,
            ),
          ),
          const SizedBox(height: 4),
          Text(text, style: const TextStyle(fontSize: 13)),
          if (action != null) ...[const SizedBox(height: 10), action],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Perlu diproses')),
              ButtonSegment(value: true, label: Text('Selesai')),
            ],
            selected: {_done},
            onSelectionChanged: (s) => setState(() => _done = s.first),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done && !snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError)
                return Center(child: Text('Gagal memuat\n${snap.error}'));
              final list = snap.data!
                  .where((h) => (h['status'] == 'diterima') == _done)
                  .toList();
              if (list.isEmpty)
                return const Center(child: Text('Tidak ada hampers'));
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _future;
                },
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final h = list[i];
                    final o = h['orders'] as Map<String, dynamic>;
                    final to = o['ship_to'] as Map<String, dynamic>?;
                    final supplies = List<Map<String, dynamic>>.from(
                      h['store_orders'] ?? [],
                    );
                    final received = supplies
                        .where((s) => s['status'] == 'diterima_admin')
                        .length;
                    final sh = _one(h['shipments']);
                    final st = h['status'] as String;
                    final msg = h['message'] as String?;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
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
                              const Icon(
                                Icons.card_giftcard,
                                color: AppColors.orange,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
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
                                hamperLabel(st),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orange,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _stepper(_stageOf[st] ?? 0),
                          _next(h, received, supplies.length, sh),
                          const Divider(height: 24),
                          Text(
                            'Pengumpulan produk ($received/${supplies.length} toko)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.green,
                            ),
                          ),
                          for (final s in supplies)
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.cream,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s['stores']?['name'] ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        for (final it
                                            in List<Map<String, dynamic>>.from(
                                              s['order_items'] ?? [],
                                            ))
                                          Text(
                                            '• ${it['product_name']} x${it['quantity']}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        Text(
                                          storeOrderLabel(
                                            'hamper_supply',
                                            s['status'],
                                          ),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (s['status'] == 'diserahkan')
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size(90, 36),
                                      ),
                                      onPressed: _busy
                                          ? null
                                          : () => _rpc('admin_receive_supply', {
                                              'p_store_order_id': s['id'],
                                            }, 'Produk diterima'),
                                      child: const Text('Terima'),
                                    ),
                                ],
                              ),
                            ),
                          const Divider(height: 24),
                          Text('Kemasan: ${h['box_name']}'),
                          if (msg != null && msg.isNotEmpty)
                            Text('Ucapan: “$msg”'),
                          if (to != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Kirim ke: ${to['recipient_name']} • ${to['phone']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              '${to['street']}, ${to['city']}, ${to['province']} ${to['postal_code'] ?? ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
