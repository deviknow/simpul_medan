import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/utils/status.dart';
import '../../../core/widgets/order_widgets.dart';

class OrderDetailPage extends StatefulWidget {
  final String id;
  const OrderDetailPage({super.key, required this.id});
  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  final _db = Supabase.instance.client;
  late Future<Map<String, dynamic>> _future = _load();
  bool _busy = false;

  Future<Map<String, dynamic>> _load() async {
    final o = await _db.from('orders').select().eq('id', widget.id).single();
    final so = await _db
        .from('store_orders')
        .select(
          'id,mode,status,stores(name),shipments(id,status,courier_name,tracking_number)',
        )
        .eq('order_id', widget.id)
        .order('created_at');
    final oh = await _db
        .from('order_hampers')
        .select(
          'id,status,box_name,box_price,message,shipments(id,status,courier_name,tracking_number)',
        )
        .eq('order_id', widget.id);
    final items = await _db
        .from('order_items')
        .select(
          'id,product_name,unit_price,quantity,store_name,store_order_id,order_hamper_id',
        )
        .eq('order_id', widget.id);
    final ids = items.map((e) => e['id']).toList();
    final rv = ids.isEmpty
        ? []
        : await _db
              .from('reviews')
              .select('order_item_id')
              .inFilter('order_item_id', ids);
    return {
      'order': o,
      'store_orders': List<Map<String, dynamic>>.from(so),
      'hampers': List<Map<String, dynamic>>.from(oh),
      'items': List<Map<String, dynamic>>.from(items),
      'reviewed': rv.map((e) => e['order_item_id']).toSet(),
    };
  }

  void _reload() => setState(() => _future = _load());

  Map<String, dynamic>? _ship(dynamic s) {
    if (s is List) return s.isEmpty ? null : Map<String, dynamic>.from(s.first);
    return s == null ? null : Map<String, dynamic>.from(s);
  }

  Future<void> _rpc(String fn, Map<String, dynamic> params, String ok) async {
    setState(() => _busy = true);
    try {
      await _db.rpc(fn, params: params);
      if (mounted) showMsg(context, ok);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review(Map<String, dynamic> item) async {
    int rating = 5;
    final c = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Ulas ${item['product_name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      onPressed: () => setS(() => rating = i),
                      icon: Icon(
                        Icons.star,
                        size: 32,
                        color: i <= rating
                            ? AppColors.orange
                            : const Color(0xFFE0DACF),
                      ),
                    ),
                ],
              ),
              TextField(
                controller: c,
                maxLines: 3,
                maxLength: 300,
                decoration: const InputDecoration(
                  hintText: 'Tulis komentarmu (opsional)',
                ),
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
      ),
    );
    final text = c.text.trim();
    c.dispose();
    if (go != true) return;
    await _rpc('submit_review', {
      'p_item_id': item['id'],
      'p_rating': rating,
      'p_comment': text.isEmpty ? null : text,
      'p_photo': null,
    }, 'Terima kasih atas ulasanmu');
  }

  Widget _card(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );

  Widget _chip(String t, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: c.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      t,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c),
    ),
  );

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: color,
          ),
        ),
      ],
    ),
  );

  Widget _shipInfo(Map<String, dynamic>? s) {
    if (s == null || s['status'] == 'disiapkan') return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        'Kurir: ${s['courier_name'] ?? '-'}  •  Resi: ${s['tracking_number'] ?? '-'}',
        style: const TextStyle(fontSize: 12, color: AppColors.muted),
      ),
    );
  }

  Widget _confirm(Map<String, dynamic>? s) {
    if (s == null || s['status'] != 'dikirim') return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(42)),
        onPressed: _busy
            ? null
            : () => _rpc('confirm_received', {
                'p_shipment_id': s['id'],
              }, 'Pesanan dikonfirmasi diterima'),
        child: const Text('Pesanan Diterima'),
      ),
    );
  }

  Widget _items(
    List<Map<String, dynamic>> items,
    bool canReview,
    Set reviewed,
  ) => Column(
    children: [
      for (final i in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i['product_name'],
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${rupiah(i['unit_price'])} x${i['quantity']}  •  ${i['store_name']}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (canReview)
                reviewed.contains(i['id'])
                    ? const Text(
                        'Sudah diulas',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      )
                    : TextButton(
                        onPressed: _busy ? null : () => _review(i),
                        child: const Text('Beri ulasan'),
                      ),
            ],
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pesanan')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const Center(child: Text('Pesanan tidak ditemukan'));
          }
          final d = snap.data!;
          final o = d['order'] as Map<String, dynamic>;
          final sos = d['store_orders'] as List<Map<String, dynamic>>;
          final hs = d['hampers'] as List<Map<String, dynamic>>;
          final items = d['items'] as List<Map<String, dynamic>>;
          final reviewed = d['reviewed'] as Set;
          final st = o['status'] as String;
          final to = Map<String, dynamic>.from(o['ship_to']);
          final directs = sos.where((s) => s['mode'] == 'direct').toList();
          final supplies = sos
              .where((s) => s['mode'] == 'hamper_supply')
              .toList();

          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              o['order_number'],
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                          ),
                          _chip(orderStatusLabel(st), orderStatusColor(st)),
                        ],
                      ),
                      Text(
                        tgl(o['created_at']),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                      if (st == 'menunggu_pembayaran') ...[
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: () async {
                            await context.push('/payment/${widget.id}');
                            _reload();
                          },
                          child: const Text('Bayar Sekarang'),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _rpc('cancel_order', {
                                  'p_order_id': widget.id,
                                }, 'Pesanan dibatalkan'),
                          child: const Text(
                            'Batalkan pesanan',
                            style: TextStyle(color: AppColors.orange),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alamat Pengiriman',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.green,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${to['recipient_name']}  •  ${to['phone']}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${to['street']}${to['district'] == null ? '' : ', ${to['district']}'}, ${to['city']}, ${to['province']} ${to['postal_code'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (st == 'menunggu_pembayaran')
                  _card(
                    Countdown(
                      expiresAt: o['expires_at'],
                      big: true,
                      onExpired: _reload,
                    ),
                  ),
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Status Pesanan',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.green,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OrderTimeline(order: o, storeOrders: sos, hampers: hs),
                      if (st == 'selesai' ||
                          st == 'dibatalkan' ||
                          st == 'kedaluwarsa')
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              if (st == 'selesai')
                                ReviewButton(
                                  orderId: widget.id,
                                  onDone: _reload,
                                ),
                              BuyAgainButton(orderId: widget.id),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                for (final s in directs)
                  Builder(
                    builder: (_) {
                      final sh = _ship(s['shipments']);
                      final its = items
                          .where((i) => i['store_order_id'] == s['id'])
                          .toList();
                      return _card(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s['stores']?['name'] ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.green,
                                    ),
                                  ),
                                ),
                                _chip(
                                  storeOrderLabel('direct', s['status']),
                                  AppColors.green,
                                ),
                              ],
                            ),
                            const Divider(height: 18),
                            _items(its, sh?['status'] == 'diterima', reviewed),
                            _shipInfo(sh),
                            _confirm(sh),
                          ],
                        ),
                      );
                    },
                  ),
                for (final h in hs)
                  Builder(
                    builder: (_) {
                      final sh = _ship(h['shipments']);
                      final its = items
                          .where((i) => i['order_hamper_id'] == h['id'])
                          .toList();
                      final msg = h['message'] as String?;
                      return _card(
                        Column(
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
                                const Expanded(
                                  child: Text(
                                    'Custom Hampers',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.green,
                                    ),
                                  ),
                                ),
                                _chip(
                                  hamperLabel(h['status']),
                                  AppColors.orange,
                                ),
                              ],
                            ),
                            const Divider(height: 18),
                            _items(its, sh?['status'] == 'diterima', reviewed),
                            const SizedBox(height: 6),
                            Text(
                              'Kemasan: ${h['box_name']} (${rupiah(h['box_price'])})',
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (msg != null && msg.isNotEmpty)
                              Text(
                                'Ucapan: “$msg”',
                                style: const TextStyle(fontSize: 12),
                              ),
                            const SizedBox(height: 10),
                            Text(
                              'Pengumpulan produk dari toko  (${supplies.where((s) => s['status'] == 'diterima_admin').length}/${supplies.length} diterima Admin)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.green,
                              ),
                            ),
                            for (final s in supplies)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(s['stores']?['name'] ?? ''),
                                    ),
                                    Text(
                                      storeOrderLabel(
                                        'hamper_supply',
                                        s['status'],
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            _shipInfo(sh),
                            _confirm(sh),
                          ],
                        ),
                      );
                    },
                  ),
                _card(
                  Column(
                    children: [
                      _row('Subtotal', rupiah(o['subtotal'])),
                      if ((o['packaging_fee'] as int) > 0)
                        _row('Biaya Kemasan', rupiah(o['packaging_fee'])),
                      _row('Ongkos Kirim', rupiah(o['shipping_total'])),
                      if ((o['discount_total'] as int) > 0)
                        _row(
                          'Diskon',
                          '- ${rupiah(o['discount_total'])}',
                          color: AppColors.green,
                        ),
                      const Divider(height: 18),
                      _row(
                        'Total',
                        rupiah(o['grand_total']),
                        bold: true,
                        color: AppColors.orange,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
