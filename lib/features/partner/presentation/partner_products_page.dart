import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../data/partner_repo.dart';
import 'product_form_page.dart';

class PartnerProductsPage extends StatefulWidget {
  const PartnerProductsPage({super.key});
  @override
  State<PartnerProductsPage> createState() => _PartnerProductsPageState();
}

class _PartnerProductsPageState extends State<PartnerProductsPage> {
  final _db = Supabase.instance.client;
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() async {
    final store = await PartnerRepo.myStore();
    if (store == null) return {'store': null, 'products': []};
    final p = await _db
        .from('products')
        .select(
          'id,name,description,price,stock,is_active,moderation_status,category_id,specs,product_images(id,url,sort_order)',
        )
        .eq('store_id', store['id'])
        .order('created_at', ascending: false);
    return {'store': store, 'products': List<Map<String, dynamic>>.from(p)};
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _open(String storeId, [Map<String, dynamic>? p]) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProductFormPage(storeId: storeId, product: p),
      ),
    );
    if (ok == true) _reload();
  }

  Future<void> _toggle(Map<String, dynamic> p, bool v) async {
    try {
      await _db.from('products').update({'is_active': v}).eq('id', p['id']);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> p) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text(
          '"${p['name']}" akan dihapus permanen. Riwayat pesanan lama tidak berubah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await _db.from('products').delete().eq('id', p['id']);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError)
          return Center(child: Text('Gagal memuat\n${snap.error}'));
        final store = snap.data!['store'] as Map<String, dynamic>?;
        if (store == null)
          return const Center(child: Text('Akunmu belum terhubung ke toko'));
        final list = snap.data!['products'] as List<Map<String, dynamic>>;
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Tambah Produk'),
            onPressed: store['status'] == 'approved'
                ? () => _open(store['id'])
                : () => showMsg(context, 'Toko belum disetujui Admin'),
          ),
          body: list.isEmpty
              ? const Center(child: Text('Belum ada produk'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final p = list[i];
                    final imgs =
                        List<Map<String, dynamic>>.from(p['product_images'])
                          ..sort(
                            (a, b) => (a['sort_order'] as int).compareTo(
                              b['sort_order'] as int,
                            ),
                          );
                    final hidden = p['moderation_status'] != 'ok';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 64,
                              height: 64,
                              child: imgs.isEmpty
                                  ? Container(
                                      color: AppColors.soft,
                                      child: const Icon(
                                        Icons.bakery_dining,
                                        color: AppColors.green,
                                      ),
                                    )
                                  : Image.network(
                                      imgs.first['url'],
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          Container(color: AppColors.soft),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () => _open(store['id'], p),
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
                                    '${rupiah(p['price'])}  •  Stok ${p['stock']}',
                                    style: const TextStyle(
                                      color: AppColors.orange,
                                    ),
                                  ),
                                  if (hidden)
                                    const Text(
                                      'Disembunyikan oleh Admin',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.red,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Switch(
                            value: p['is_active'] == true,
                            activeColor: AppColors.green,
                            onChanged: (v) => _toggle(p, v),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.orange,
                            ),
                            onPressed: () => _delete(p),
                          ),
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
