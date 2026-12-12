import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/utils/status.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key});
  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> with LiveReload<AdminOrdersPage> {
  @override
  List<String> get liveTables => ['orders', 'payments'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  String? _status;
  late Future<List<Map<String, dynamic>>> _future = _load();

  static const _statuses = {
    null: 'Semua',
    'menunggu_pembayaran': 'Menunggu bayar',
    'dibayar': 'Dibayar',
    'diproses': 'Diproses',
    'selesai': 'Selesai',
    'dibatalkan': 'Dibatalkan',
    'kedaluwarsa': 'Kedaluwarsa',
  };

  Future<List<Map<String, dynamic>>> _load() async {
    var q = _db
        .from('orders')
        .select(
          'id,order_number,status,grand_total,created_at,profiles(full_name),payments(method_code,status)',
        );
    if (_status != null) q = q.eq('status', _status!);
    final d = await q.order('created_at', ascending: false).limit(200);
    return List<Map<String, dynamic>>.from(d);
  }

  void _reload() => setState(() => _future = _load());

  Map<String, dynamic>? _one(dynamic s) {
    if (s is List) return s.isEmpty ? null : Map<String, dynamic>.from(s.first);
    return s == null ? null : Map<String, dynamic>.from(s);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            children: [
              for (final e in _statuses.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: _status == e.key,
                    selectedColor: AppColors.green,
                    labelStyle: TextStyle(
                      color: _status == e.key ? Colors.white : AppColors.green,
                    ),
                    onSelected: (_) {
                      _status = e.key;
                      _reload();
                    },
                  ),
                ),
            ],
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
              final list = snap.data!;
              if (list.isEmpty)
                return const Center(child: Text('Tidak ada transaksi'));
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
                    final st = o['status'] as String;
                    final pay = _one(o['payments']);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o['order_number'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.green,
                                  ),
                                ),
                                Text(
                                  '${o['profiles']?['full_name'] ?? '-'}  •  ${tgl(o['created_at'])}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                                Text(
                                  'Bayar: ${(pay?['method_code'] ?? '-').toString().toUpperCase()} (${pay?['status'] ?? '-'})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                rupiah(o['grand_total']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.orange,
                                ),
                              ),
                              Text(
                                orderStatusLabel(st),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: orderStatusColor(st),
                                ),
                              ),
                            ],
                          ),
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
