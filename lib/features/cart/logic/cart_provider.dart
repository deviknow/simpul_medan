import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CartProvider extends ChangeNotifier {
  final _db = Supabase.instance.client;
  int count = 0;

  CartProvider() {
    _db.auth.onAuthStateChange.listen((_) => refresh());
    refresh();
  }

  Future<void> refresh() async {
    if (_db.auth.currentUser == null) {
      count = 0;
    } else {
      try {
        final d = await _db.from('cart_items').select('id');
        count = d.length;
      } catch (_) {}
    }
    notifyListeners();
  }
}