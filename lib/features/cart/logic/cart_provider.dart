import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CartItem {
  final String id, productId, name, storeName;
  final int price, stock;
  int quantity;
  bool selected;
  final String? imageUrl;

  CartItem({
    required this.id,
    required this.productId,
    required this.name,
    required this.storeName,
    required this.price,
    required this.stock,
    required this.quantity,
    required this.selected,
    this.imageUrl,
  });

  factory CartItem.fromMap(Map<String, dynamic> m) {
    final p = m['products'] as Map<String, dynamic>;
    final imgs = List<Map<String, dynamic>>.from(p['product_images'] ?? []);
    imgs.sort(
      (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
    );
    return CartItem(
      id: m['id'],
      productId: p['id'],
      name: p['name'],
      storeName: p['stores']?['name'] ?? '',
      price: p['price'],
      stock: p['stock'],
      quantity: m['quantity'],
      selected: m['is_selected'],
      imageUrl: imgs.isEmpty ? null : imgs.first['url'],
    );
  }
}

class CartProvider extends ChangeNotifier {
  final _db = Supabase.instance.client;
  List<CartItem> items = [];
  String? voucherCode;
  String? voucherTitle;

  int get count => items.length;
  int get selectedCount => items.where((i) => i.selected).length;
  int get selectedSubtotal => items
      .where((i) => i.selected)
      .fold(0, (s, i) => s + i.price * i.quantity);
  bool get allSelected => items.isNotEmpty && items.every((i) => i.selected);

  CartProvider() {
    _db.auth.onAuthStateChange.listen((_) => refresh());
    refresh();
  }

  Future<void> refresh() async {
    if (_db.auth.currentUser == null) {
      items = [];
      voucherCode = null;
      voucherTitle = null;
    } else {
      try {
        final d = await _db
            .from('cart_items')
            .select(
              'id,quantity,is_selected,products(id,name,price,stock,stores(name),product_images(url,sort_order))',
            )
            .order('created_at');
        items = d
            .where((m) => m['products'] != null)
            .map<CartItem>((m) => CartItem.fromMap(m))
            .toList();
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> setQty(CartItem i, int q) async {
    if (q < 1) return;
    i.quantity = q;
    notifyListeners();
    try {
      await _db.from('cart_items').update({'quantity': q}).eq('id', i.id);
    } catch (_) {
      await refresh();
    }
  }

  Future<void> setSelected(CartItem i, bool v) async {
    i.selected = v;
    notifyListeners();
    try {
      await _db.from('cart_items').update({'is_selected': v}).eq('id', i.id);
    } catch (_) {
      await refresh();
    }
  }

  Future<void> setAll(bool v) async {
    if (items.isEmpty) return;
    for (final i in items) {
      i.selected = v;
    }
    notifyListeners();
    try {
      await _db
          .from('cart_items')
          .update({'is_selected': v})
          .inFilter('id', items.map((e) => e.id).toList());
    } catch (_) {
      await refresh();
    }
  }

  Future<void> remove(CartItem i) async {
    items.remove(i);
    notifyListeners();
    try {
      await _db.from('cart_items').delete().eq('id', i.id);
    } catch (_) {
      await refresh();
    }
  }

  void setVoucher(String code, String title) {
    voucherCode = code;
    voucherTitle = title;
    notifyListeners();
  }

  void clearVoucher() {
    voucherCode = null;
    voucherTitle = null;
    notifyListeners();
  }
}
