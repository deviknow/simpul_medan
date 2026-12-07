import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/cart_button.dart';
import '../../../core/widgets/product_card.dart';
import '../../cart/logic/cart_provider.dart';
import '../data/catalog_repository.dart';
import '../data/models.dart';

class StoreDetailPage extends StatefulWidget {
  final String id;
  const StoreDetailPage({super.key, required this.id});
  @override
  State<StoreDetailPage> createState() => _StoreDetailPageState();
}

class _StoreDetailPageState extends State<StoreDetailPage> {
  final _db = Supabase.instance.client;
  late final Future<List<dynamic>> _future = _load();

  Future<List<dynamic>> _load() async {
    final s = await _db
        .from('stores')
        .select(
          'id,name,description,city,rating_avg,store_social_media(platform,url)',
        )
        .eq('id', widget.id)
        .single();
    final p = await _db
        .from('products')
        .select(
          'id,name,price,stock,rating_avg,sold_count,stores(name),product_images(url,sort_order)',
        )
        .eq('store_id', widget.id)
        .order('sold_count', ascending: false);
    return [s, p.map<Product>((m) => Product.fromMap(m)).toList()];
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (!ok && mounted) showMsg(context, 'Tidak dapat membuka tautan');
  }

  Future<void> _add(Product p) async {
    try {
      await CatalogRepository().addToCart(p.id);
      if (!mounted) return;
      context.read<CartProvider>().refresh();
      showMsg(context, '${p.name} ditambahkan ke keranjang');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Toko'),
        actions: const [CartButton()],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const Center(
              child: Text('Toko tidak ditemukan atau belum aktif'),
            );
          }
          final s = snap.data![0] as Map<String, dynamic>;
          final products = snap.data![1] as List<Product>;
          final socials = List<Map<String, dynamic>>.from(
            s['store_social_media'] ?? [],
          );
          const icons = {
            'instagram': Icons.camera_alt_outlined,
            'tiktok': Icons.music_note,
            'facebook': Icons.facebook,
          };
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['name'],
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AppColors.orange,
                        ),
                        Text(
                          ' ${s['city'] ?? 'Medan'}, Sumatera Utara',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.star, size: 16, color: Colors.amber),
                        Text(
                          ' ${(s['rating_avg'] as num).toStringAsFixed(1)} Rating Toko    ',
                        ),
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 16,
                          color: AppColors.green,
                        ),
                        Text(' ${products.length} Produk'),
                      ],
                    ),
                    const Divider(height: 24),
                    Text(s['description'] ?? ''),
                    if (socials.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'Media Sosial Toko',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.green,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final m in socials)
                            ActionChip(
                              avatar: Icon(
                                icons[m['platform']] ?? Icons.link,
                                size: 18,
                              ),
                              label: Text(
                                '${m['platform']}'.replaceFirstMapped(
                                  RegExp(r'^.'),
                                  (x) => x[0]!.toUpperCase(),
                                ),
                              ),
                              onPressed: () => _open(m['url']),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(0, 20, 0, 4),
                child: Text(
                  'Produk dari Toko Ini',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'Jelajahi pilihan produk lain dari UMKM ini.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
              if (products.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Toko ini belum punya produk')),
                ),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisExtent: 285,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: products.length,
                itemBuilder: (_, i) => ProductCard(
                  product: products[i],
                  onAdd: () => _add(products[i]),
                  onTap: () => context.push('/product/${products[i].id}'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
