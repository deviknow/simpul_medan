import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/cart_button.dart';
import '../../../core/widgets/rating_widgets.dart';
import '../../cart/logic/cart_provider.dart';
import '../data/catalog_repository.dart';

class ProductDetailPage extends StatefulWidget {
  final String id;
  const ProductDetailPage({super.key, required this.id});
  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  final _db = Supabase.instance.client;
  late final Future<List<dynamic>> _future = _load();
  int _qty = 1, _img = 0;
  bool _busy = false;

  Future<List<dynamic>> _load() async {
    final p = await _db
        .from('products')
        .select(
          'id,name,description,price,stock,specs,rating_avg,sold_count,store_id,stores(id,name),product_images(url,sort_order)',
        )
        .eq('id', widget.id)
        .single();
    final r = await _db
        .from('reviews')
        .select('reviewer_name,rating,comment,created_at')
        .eq('product_id', widget.id)
        .order('created_at', ascending: false);
    return [p, List<Map<String, dynamic>>.from(r)];
  }

  Future<void> _add(int stock) async {
    setState(() => _busy = true);
    try {
      await CatalogRepository().addToCart(widget.id, qty: _qty);
      if (!mounted) return;
      context.read<CartProvider>().refresh();
      showMsg(context, 'Ditambahkan ke keranjang');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(Widget child) => Container(
    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Produk')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Produk')),
            body: const Center(
              child: Text('Produk tidak ditemukan atau tidak tersedia'),
            ),
          );
        }
        final p = snap.data![0] as Map<String, dynamic>;
        final reviews = snap.data![1] as List<Map<String, dynamic>>;
        final imgs = List<Map<String, dynamic>>.from(p['product_images'] ?? [])
          ..sort(
            (a, b) =>
                (a['sort_order'] as int).compareTo(b['sort_order'] as int),
          );
        final stock = p['stock'] as int;
        final specs = Map<String, dynamic>.from(p['specs'] ?? {});
        final store = p['stores'] as Map<String, dynamic>?;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Detail Produk'),
            actions: const [CartButton()],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SizedBox(
                height: 260,
                child: Stack(
                  children: [
                    imgs.isEmpty
                        ? Container(
                            color: AppColors.soft,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.bakery_dining,
                              size: 72,
                              color: AppColors.green,
                            ),
                          )
                        : PageView.builder(
                            itemCount: imgs.length,
                            onPageChanged: (i) => setState(() => _img = i),
                            itemBuilder: (_, i) => Image.network(
                              imgs[i]['url'],
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  Container(color: AppColors.soft),
                            ),
                          ),
                    if (imgs.length > 1)
                      Positioned(
                        bottom: 10,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < imgs.length; i++)
                              Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                width: i == _img ? 18 : 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: i == _img
                                      ? Colors.white
                                      : Colors.white54,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p['name'],
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: store == null
                          ? null
                          : () => context.push('/store/${store['id']}'),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.storefront,
                            size: 16,
                            color: AppColors.orange,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${store?['name'] ?? ''} ›',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      rupiah(p['price']),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.orange,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.star, size: 16, color: Colors.amber),
                        Text(
                          ' ${(p['rating_avg'] as num).toStringAsFixed(1)} (${reviews.length} ulasan)  |  ${p['sold_count']} terjual',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      stock > 0 ? 'Stok: $stock' : 'Stok habis',
                      style: TextStyle(
                        fontSize: 12,
                        color: stock > 0 ? AppColors.muted : Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Deskripsi Produk',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(p['description'] ?? '-'),
                  ],
                ),
              ),
              if (specs.isNotEmpty)
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Spesifikasi Produk',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.green,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final e in specs.entries)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 110,
                                child: Text(
                                  e.key,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                              Expanded(child: Text('${e.value}')),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rating & Ulasan',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    const SizedBox(height: 12),
                    RatingSummary(
                      avg: (p['rating_avg'] as num).toDouble(),
                      reviews: reviews,
                    ),
                    const SizedBox(height: 14),
                    if (reviews.isEmpty)
                      const Text(
                        'Belum ada ulasan untuk produk ini.',
                        style: TextStyle(color: AppColors.muted),
                      )
                    else ...[
                      for (final r in reviews.take(2)) ReviewTile(r),
                      Center(
                        child: TextButton(
                          onPressed: () =>
                              context.push('/product/${widget.id}/reviews'),
                          child: const Text('Lihat Selengkapnya →'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 10,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  IconButton(
                    onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(
                    '$_qty',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    onPressed: _qty < stock
                        ? () => setState(() => _qty++)
                        : () => showMsg(context, 'Stok hanya tersisa $stock'),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: (_busy || stock <= 0)
                          ? null
                          : () => _add(stock),
                      child: Text(
                        stock <= 0 ? 'Stok habis' : 'Tambah ke Keranjang',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
