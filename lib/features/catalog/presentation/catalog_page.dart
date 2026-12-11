import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/cart_button.dart';
import '../../../core/widgets/product_card.dart';
import '../../cart/logic/cart_provider.dart';
import '../data/catalog_repository.dart';
import '../data/models.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _repo = CatalogRepository();
  final _search = TextEditingController();
  late final Future<List<Map<String, dynamic>>> _cats = _repo.categories();
  late final Future<List<String>> _cities = _repo.cities();
  late Future<List<Product>> _products = _fetch();
  String? _categoryId, _city;
  String _sort = 'popular';
  int? _minPrice, _maxPrice;
  double? _minRating;

  static const _sorts = {
    'popular': 'Terpopuler',
    'price_asc': 'Harga terendah',
    'price_desc': 'Harga tertinggi',
    'rating': 'Rating tertinggi',
  };

  bool get _hasFilter =>
      _minPrice != null ||
      _maxPrice != null ||
      _minRating != null ||
      _city != null;

  Future<List<Product>> _fetch() => _repo.products(
    categoryId: _categoryId,
    query: _search.text,
    sort: _sort,
    minPrice: _minPrice,
    maxPrice: _maxPrice,
    minRating: _minRating,
    city: _city,
  );

  void _reload() {
    setState(() {
      _products = _fetch();
    });
  }

  void _resetFilter() {
    _minPrice = _maxPrice = null;
    _minRating = null;
    _city = null;
    _reload();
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

  Future<void> _openFilter() async {
    final minC = TextEditingController(text: _minPrice?.toString() ?? '');
    final maxC = TextEditingController(text: _maxPrice?.toString() ?? '');
    double? rating = _minRating;
    String? city = _city;
    final cities = await _cities;
    if (!mounted) return;

    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Filter Produk',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Rentang harga (Rp)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: minC,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Minimum'),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('—'),
                    ),
                    Expanded(
                      child: TextField(
                        controller: maxC,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Maksimum'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Rating minimum',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final r in <double?>[null, 4.0, 4.5])
                      ChoiceChip(
                        label: Text(r == null ? 'Semua' : '★ $r+'),
                        selected: rating == r,
                        selectedColor: AppColors.green,
                        labelStyle: TextStyle(
                          color: rating == r ? Colors.white : AppColors.green,
                        ),
                        onSelected: (_) => setS(() => rating = r),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Lokasi toko',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in <String?>[null, ...cities])
                      ChoiceChip(
                        label: Text(c ?? 'Semua'),
                        selected: city == c,
                        selectedColor: AppColors.green,
                        labelStyle: TextStyle(
                          color: city == c ? Colors.white : AppColors.green,
                        ),
                        onSelected: (_) => setS(() => city = c),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: AppColors.green,
                          side: const BorderSide(color: AppColors.green),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          minC.clear();
                          maxC.clear();
                          setS(() {
                            rating = null;
                            city = null;
                          });
                        },
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Terapkan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final lo = int.tryParse(minC.text.trim());
    final hi = int.tryParse(maxC.text.trim());
    // jangan dispose di sini: animasi tutup sheet masih memakai controller.
    // Controller dibuang otomatis oleh garbage collector (tidak ada listener lain).
    if (apply != true) return;
    if (lo != null && hi != null && lo > hi) {
      if (mounted)
        showMsg(context, 'Harga minimum tidak boleh lebih besar dari maksimum');
      return;
    }
    _minPrice = lo;
    _maxPrice = hi;
    _minRating = rating;
    _city = city;
    _reload();
  }

  Widget _chip(String label, VoidCallback onRemove) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: InputChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onDeleted: onRemove,
      backgroundColor: AppColors.soft,
      side: BorderSide.none,
    ),
  );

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
              onChanged: (_) => setState(() {}),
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
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.green,
                    backgroundColor: _hasFilter ? AppColors.soft : null,
                    side: const BorderSide(color: AppColors.green),
                    minimumSize: const Size(0, 38),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _openFilter,
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('Filter'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        if (_minPrice != null || _maxPrice != null)
                          _chip(
                            'Harga ${_minPrice != null ? rupiah(_minPrice!) : '0'} - ${_maxPrice != null ? rupiah(_maxPrice!) : '∞'}',
                            () {
                              _minPrice = _maxPrice = null;
                              _reload();
                            },
                          ),
                        if (_minRating != null)
                          _chip('★ ${_minRating!}+', () {
                            _minRating = null;
                            _reload();
                          }),
                        if (_city != null)
                          _chip(_city!, () {
                            _city = null;
                            _reload();
                          }),
                      ],
                    ),
                  ),
                ),
                if (_hasFilter)
                  TextButton(
                    onPressed: _resetFilter,
                    child: const Text('Reset'),
                  ),
              ],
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
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Produk tidak ditemukan'),
                        if (_hasFilter)
                          TextButton(
                            onPressed: _resetFilter,
                            child: const Text('Hapus semua filter'),
                          ),
                      ],
                    ),
                  );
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
