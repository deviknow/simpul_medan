import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/utils/live_reload.dart';
import '../../../core/widgets/banner_carousel.dart';
import '../../../core/widgets/cart_button.dart';
import '../../../core/widgets/product_card.dart';
import '../../cart/logic/cart_provider.dart';
import '../data/catalog_repository.dart';
import '../data/models.dart';
import '../../../core/utils/live_reload.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with LiveReload<HomePage> {
  @override
  List<String> get liveTables => [
    'banners',
    'hamper_templates',
    'hamper_template_items',
    'box_types',
    'products',
    'stores',
  ];
  @override
  void liveRefresh() => setState(() => _future = _load());

  final _repo = CatalogRepository();
  late Future<List<Object?>> _future = _load();

  Future<List<Object?>> _load() => Future.wait<Object?>([
    _repo.products(limit: 8),
    _repo.templates(),
    _repo.stores(),
    _repo.banners(),
  ]);

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _add(Product p) async {
    try {
      await _repo.addToCart(p.id);
      if (!mounted) return;
      context.read<CartProvider>().refresh();
      showMsg(context, '${p.name} ditambahkan ke keranjang');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _useTemplate(Map<String, dynamic> t) async {
    try {
      await _repo.applyTemplate(t['id']);
      if (mounted) context.go('/hampers?from=template');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Widget _title(String t, {VoidCallback? onAll}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            t,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.green,
            ),
          ),
        ),
        if (onAll != null)
          TextButton(onPressed: onAll, child: const Text('Lihat Semua')),
      ],
    ),
  );

  PreferredSizeWidget _header() => AppBar(
    backgroundColor: AppColors.green,
    foregroundColor: Colors.white,
    centerTitle: true,
    leadingWidth: 56,
    leading: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 0, 8),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.orange,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: const Text(
          'S',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
    title: const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Simpul Medan',
          style: TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          'Oleh-oleh Khas Medan',
          style: TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    ),
    actions: const [CartButton(onDark: true)],
  );

  Widget _templateImage(Map<String, dynamic> t) {
    final img = t['image_url'] as String?;
    final fallback = Container(
      color: AppColors.peach,
      child: const Icon(Icons.card_giftcard, color: AppColors.orange),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 72,
        height: 72,
        child: (img != null && img.isNotEmpty)
            ? Image.network(
                img,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _header(),
      body: FutureBuilder<List<Object?>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done && !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Gagal memuat data\n${snap.error}',
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: _refresh,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            );
          }
          final products = snap.data![0] as List<Product>;
          final templates = snap.data![1] as List<Map<String, dynamic>>;
          final stores = snap.data![2] as List<Map<String, dynamic>>;
          final banners = snap.data![3] as List<Map<String, dynamic>>;

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              children: [
                if (banners.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  BannerCarousel(
                    key: ValueKey(banners.length),
                    banners: banners,
                    onTap: () => context.go('/catalog'),
                  ),
                ],
                _title(
                  'Produk Terpopuler',
                  onAll: () => context.go('/catalog'),
                ),
                SizedBox(
                  height: 285,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: products.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => SizedBox(
                      width: 170,
                      child: ProductCard(
                        product: products[i],
                        onAdd: () => _add(products[i]),
                        onTap: () => context.push('/product/${products[i].id}'),
                      ),
                    ),
                  ),
                ),
                if (templates.isNotEmpty) ...[
                  _title('Hampers Rekomendasi'),
                  ...templates.map(
                    (t) => Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          _templateImage(t),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t['name'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.green,
                                  ),
                                ),
                                Text(
                                  'Isi ${t['item_count']} produk khas Medan',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  rupiah(t['total']),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.orange,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => _useTemplate(t),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(80, 38),
                            ),
                            child: const Text(
                              'Pakai',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                _title('Toko UMKM Pilihan'),
                SizedBox(
                  height: 130,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: stores.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final s = stores[i];
                      return GestureDetector(
                        onTap: () => context.push('/store/${s['id']}'),
                        child: Container(
                          width: 240,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['name'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.green,
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    size: 14,
                                    color: Colors.amber,
                                  ),
                                  Text(
                                    (s['rating_avg'] as num).toStringAsFixed(1),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s['description'] ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}
