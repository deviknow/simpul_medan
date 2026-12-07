import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/product_card.dart';
import '../data/catalog_repository.dart';
import '../data/models.dart';
import '../../../core/widgets/cart_button.dart';

import 'package:provider/provider.dart';

import '../../cart/logic/cart_provider.dart';

import 'package:go_router/go_router.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _repo = CatalogRepository();
  final _search = TextEditingController();
  late Future<List<Map<String, dynamic>>> _cats = _repo.categories();
  late Future<List<Product>> _products = _fetch();
  String? _categoryId;
  String _sort = 'popular';

  static const _sorts = {
    'popular': 'Terpopuler',
    'price_asc': 'Harga terendah',
    'price_desc': 'Harga tertinggi',
    'rating': 'Rating tertinggi',
  };

  Future<List<Product>> _fetch() =>
      _repo.products(categoryId: _categoryId, query: _search.text, sort: _sort);

  void _reload() => setState(() => _products = _fetch());

  Future<void> _add(Product p) async {
    try {
      await _repo.addToCart(p.id);
      if (mounted) context.read<CartProvider>().refresh();
      if (mounted) showMsg(context, '${p.name} ditambahkan ke keranjang');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Katalog Produk'),
        actions: const [CartButton()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _reload(),
              decoration: InputDecoration(
                hintText: 'Cari produk...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          _reload();
                        },
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            height: 44,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _cats,
              builder: (context, snap) {
                final cats = snap.data ?? [];
                return ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final c in [
                      {'id': null, 'name': 'Semua'},
                      ...cats,
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(c['name'] as String),
                          selected: _categoryId == c['id'],
                          selectedColor: AppColors.green,
                          labelStyle: TextStyle(
                            color: _categoryId == c['id']
                                ? Colors.white
                                : AppColors.green,
                          ),
                          onSelected: (_) {
                            _categoryId = c['id'] as String?;
                            _reload();
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Row(
              children: [
                FutureBuilder<List<Product>>(
                  future: _products,
                  builder: (_, s) => Text(
                    s.hasData ? '${s.data!.length} Produk' : '',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.green,
                    ),
                  ),
                ),
                const Spacer(),
                DropdownButton<String>(
                  value: _sort,
                  underline: const SizedBox(),
                  items: _sorts.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    _sort = v!;
                    _reload();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Product>>(
              future: _products,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Text(
                      'Gagal memuat produk\n${snap.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                final items = snap.data!;
                if (items.isEmpty) {
                  return const Center(child: Text('Produk tidak ditemukan'));
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 240,
                    mainAxisExtent: 285,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: items.length,
                  itemBuilder: (_, i) => ProductCard(
                    product: items[i],
                    onAdd: () => _add(items[i]),
                    onTap: () => context.push('/product/${items[i].id}'),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
