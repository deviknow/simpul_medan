import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/utils/status.dart';
import 'live_reload.dart';

enum _Range { today, d7, d30, d90, all, custom }

class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});
  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage>
    with LiveReload<AdminReportsPage> {
  @override
  List<String> get liveTables => ['orders', 'order_items'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  _Range _range = _Range.d30;
  DateTimeRange? _custom;
  late Future<Map<String, dynamic>> _f = _load();

  static const _labels = {
    _Range.today: 'Hari ini',
    _Range.d7: '7 hari',
    _Range.d30: '30 hari',
    _Range.d90: '90 hari',
    _Range.all: 'Semua',
  };

  (DateTime?, DateTime?) _bounds() {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    switch (_range) {
      case _Range.today:
        return (today, null);
      case _Range.d7:
        return (today.subtract(const Duration(days: 6)), null);
      case _Range.d30:
        return (today.subtract(const Duration(days: 29)), null);
      case _Range.d90:
        return (today.subtract(const Duration(days: 89)), null);
      case _Range.all:
        return (null, null);
      case _Range.custom:
        final c = _custom!;
        final end = DateTime(c.end.year, c.end.month, c.end.day);
        return (c.start, end.add(const Duration(days: 1)));
    }
  }

  Future<Map<String, dynamic>> _load() async {
    final (from, to) = _bounds();
    final r = await _db.rpc(
      'admin_report',
      params: {
        'p_from': from?.toUtc().toIso8601String(),
        'p_to': to?.toUtc().toIso8601String(),
      },
    );
    return Map<String, dynamic>.from(r as Map);
  }

  void _reload() => setState(() => _f = _load());

  void _pick(_Range r) {
    setState(() {
      _range = r;
      _f = _load();
    });
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: now,
      initialDateRange: _custom,
    );
    if (r == null) return;
    _custom = r;
    _pick(_Range.custom);
  }

  String get _periodText {
    if (_range == _Range.all) return 'Periode: semua waktu';
    final (from, to) = _bounds();
    final end = to == null
        ? DateTime.now()
        : to.subtract(const Duration(days: 1));
    return 'Periode: ${tgl(from!.toIso8601String())} – ${tgl(end.toIso8601String())}';
  }

  Widget _stat(String label, String value, IconData icon) => Container(
    width: 175,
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
            fontSize: 20,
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

  Widget _section(String title, List<Widget> rows, String empty) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.green,
          ),
        ),
        const Divider(height: 20),
        if (rows.isEmpty)
          Text(empty, style: const TextStyle(color: AppColors.muted)),
        ...rows,
      ],
    ),
  );

  Widget _line(String l, String r, {String? sub}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (sub != null)
                Text(
                  sub,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
            ],
          ),
        ),
        Text(
          r,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.orange,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            children: [
              for (final e in _labels.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: _range == e.key,
                    selectedColor: AppColors.green,
                    labelStyle: TextStyle(
                      color: _range == e.key ? Colors.white : AppColors.green,
                    ),
                    onSelected: (_) => _pick(e.key),
                  ),
                ),
              ChoiceChip(
                avatar: Icon(
                  Icons.date_range,
                  size: 16,
                  color: _range == _Range.custom
                      ? Colors.white
                      : AppColors.green,
                ),
                label: Text(
                  _range == _Range.custom && _custom != null
                      ? '${tgl(_custom!.start.toIso8601String())} – ${tgl(_custom!.end.toIso8601String())}'
                      : 'Pilih tanggal',
                ),
                selected: _range == _Range.custom,
                selectedColor: AppColors.green,
                labelStyle: TextStyle(
                  color: _range == _Range.custom
                      ? Colors.white
                      : AppColors.green,
                ),
                onSelected: (_) => _pickCustom(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _periodText,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _f,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done &&
                  !snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError)
                return Center(child: Text('Gagal memuat\n${snap.error}'));
              final r = snap.data!;
              final byStatus = Map<String, dynamic>.from(r['by_status'] ?? {});
              final stores = List<Map<String, dynamic>>.from(
                r['by_store'] ?? [],
              );
              final top = List<Map<String, dynamic>>.from(
                r['top_products'] ?? [],
              );
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _f;
                },
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _stat(
                          'Pesanan dibayar',
                          '${r['orders']}',
                          Icons.receipt_long_outlined,
                        ),
                        _stat(
                          'Total transaksi',
                          rupiah(r['revenue']),
                          Icons.payments_outlined,
                        ),
                        _stat(
                          'Item terjual',
                          '${r['items_sold']}',
                          Icons.shopping_bag_outlined,
                        ),
                        _stat(
                          'Pelanggan',
                          '${r['customers']}',
                          Icons.people_outline,
                        ),
                        _stat(
                          'Pesanan hampers',
                          '${r['hamper_orders']}',
                          Icons.card_giftcard_outlined,
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Total transaksi termasuk ongkir dan kemasan. Penjualan per toko dan produk hanya menghitung harga produk.',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ),
                    _section('Pesanan per status', [
                      for (final e in byStatus.entries)
                        _line(orderStatusLabel(e.key), '${e.value}'),
                    ], 'Belum ada pesanan'),
                    _section('Penjualan per toko', [
                      for (final s in stores)
                        _line(
                          '${s['store']}',
                          rupiah(s['revenue']),
                          sub: '${s['qty']} item',
                        ),
                    ], 'Belum ada penjualan'),
                    _section('Produk terlaris', [
                      for (final p in top)
                        _line(
                          '${p['name']}',
                          '${p['qty']} terjual',
                          sub: rupiah(p['revenue']),
                        ),
                    ], 'Belum ada penjualan'),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
