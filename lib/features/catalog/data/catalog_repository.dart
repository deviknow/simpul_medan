import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

class CatalogRepository {
  final _db = Supabase.instance.client;

  // stores!inner dibutuhkan agar filter kota (stores.city) bisa diterapkan
  static const _cols =
      'id,name,price,stock,rating_avg,sold_count,stores!inner(name,city),product_images(url,sort_order)';

  Future<List<Product>> products({
    String? categoryId,
    String? query,
    String sort = 'popular',
    int? limit,
    int? minPrice,
    int? maxPrice,
    double? minRating,
    String? city,
  }) async {
    var q = _db.from('products').select(_cols);
    if (categoryId != null) q = q.eq('category_id', categoryId);
    if (query != null && query.trim().isNotEmpty) {
      q = q.ilike('name', '%${query.trim()}%');
    }
    if (minPrice != null) q = q.gte('price', minPrice);
    if (maxPrice != null) q = q.lte('price', maxPrice);
    if (minRating != null) q = q.gte('rating_avg', minRating);
    if (city != null) q = q.eq('stores.city', city);
    final ordered = switch (sort) {
      'price_asc' => q.order('price', ascending: true),
      'price_desc' => q.order('price', ascending: false),
      'rating' => q.order('rating_avg', ascending: false),
      _ => q.order('sold_count', ascending: false),
    };
    final data = await ordered.limit(limit ?? 100);
    return data.map<Product>((m) => Product.fromMap(m)).toList();
  }

  Future<List<Map<String, dynamic>>> categories() async {
    final d = await _db
        .from('categories')
        .select('id,name')
        .order('sort_order');
    return List<Map<String, dynamic>>.from(d);
  }

  Future<List<String>> cities() async {
    final d = await _db.from('stores').select('city').eq('status', 'approved');
    final s = <String>{};
    for (final r in d) {
      final c = (r['city'] as String?)?.trim();
      if (c != null && c.isNotEmpty) s.add(c);
    }
    return s.toList()..sort();
  }

  Future<List<Map<String, dynamic>>> stores() async {
    final d = await _db
        .from('stores')
        .select('id,name,description,rating_avg')
        .eq('status', 'approved')
        .limit(10);
    return List<Map<String, dynamic>>.from(d);
  }

  Future<List<Map<String, dynamic>>> banners() async {
    final d = await _db
        .from('banners')
        .select('title,subtitle,image_url')
        .eq('is_active', true)
        .order('sort_order');
    return List<Map<String, dynamic>>.from(d);
  }

  /// Template hampers + harga total (isi + kotak) dihitung di sini.
  Future<List<Map<String, dynamic>>> templates() async {
    final d = await _db
        .from('hamper_templates')
        .select(
          'id,name,description,image_url,box_types(name,price),hamper_template_items(quantity,products(price))',
        )
        .eq('is_active', true);
    return List<Map<String, dynamic>>.from(d).map((t) {
      int total = (t['box_types']?['price'] as int?) ?? 0;
      final items = List<Map<String, dynamic>>.from(t['hamper_template_items']);
      for (final i in items) {
        total +=
            (i['quantity'] as int) * ((i['products']?['price'] as int?) ?? 0);
      }
      return {...t, 'total': total, 'item_count': items.length};
    }).toList();
  }

  Future<void> applyTemplate(String templateId) async {
    await _db.rpc(
      'hamper_release',
    ); // buang draf lama, kembalikan produk keranjang
    await _db.rpc(
      'apply_hamper_template',
      params: {'p_template_id': templateId},
    );
  }

  Future<void> addToCart(String productId, {int qty = 1}) async {
    await _db.rpc(
      'add_to_cart',
      params: {'p_product_id': productId, 'p_qty': qty},
    );
  }
}
