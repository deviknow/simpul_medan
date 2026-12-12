import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';

class AdminProductsPage extends StatefulWidget {
  const AdminProductsPage({super.key});
  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> with LiveReload<AdminProductsPage> {
  @override
  List<String> get liveTables => ['products', 'stores'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  final _q = TextEditingController();
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final d = await _db
        .from('products')
        .select('id,name,price,stock,is_active,moderation_status,stores(name)')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(d);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _toggle(Map<String, dynamic> p) async {
    final hide = p['moderation_status'] == 'ok';
    try {
      await _db.rpc(
        'admin_set_product_moderation',
        params: {
          'p_id': p['id'],
          'p_status': hide ? 'disembunyikan_admin' : 'ok',
        },
      );
      if (mounted)
        showMsg(
          context,
          hide ? 'Produk disembunyikan' : 'Produk ditampilkan lagi',
        );
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _q,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Cari produk atau toko...',
              prefixIcon: Icon(Icons.search),
            ),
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
              final k = _q.text.trim().toLowerCase();
              final list = snap.data!
                  .where(
                    (p) =>
                        k.isEmpty ||
                        '${p['name']}'.toLowerCase().contains(k) ||
                        '${p['stores']?['name']}'.toLowerCase().contains(k),
                  )
                  .toList();
              if (list.isEmpty)
                return const Center(child: Text('Produk tidak ditemukan'));
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _future;
                },
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final p = list[i];
                    final hidden = p['moderation_status'] != 'ok';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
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
                                  p['name'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.green,
                                  ),
                                ),
                                Text(
                                  '${p['stores']?['name'] ?? '-'}  •  ${rupiah(p['price'])}  •  Stok ${p['stock']}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                                Text(
                                  hidden
                                      ? 'Disembunyikan Admin'
                                      : (p['is_active'] == true
                                            ? 'Tampil'
                                            : 'Dinonaktifkan mitra'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: hidden
                                        ? Colors.red
                                        : AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: hidden
                                  ? AppColors.green
                                  : Colors.red,
                            ),
                            onPressed: () => _toggle(p),
                            child: Text(hidden ? 'Tampilkan' : 'Sembunyikan'),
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
