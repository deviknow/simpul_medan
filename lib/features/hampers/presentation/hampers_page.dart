import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/cart_button.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/data/models.dart';

class HampersPage extends StatefulWidget {
  const HampersPage({super.key});
  @override
  State<HampersPage> createState() => _HampersPageState();
}

class _HampersPageState extends State<HampersPage> {
  final _db = Supabase.instance.client;
  final _repo = CatalogRepository();
  final _search = TextEditingController();
  final _msg = TextEditingController();
  String? _hamperId, _boxId, _cat, _error;
  List<Map<String, dynamic>> _items = [], _boxes = [], _cats = [];
  List<Product> _products = [];
  bool _loading = true, _busy = false, _msgLoaded = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<Map<String, dynamic>> _fetchHamper() => _db
      .from('hampers')
      .select(
        'id,box_type_id,message,hamper_items(id,quantity,products(id,name,price,stock,stores(name),product_images(url,sort_order)))',
      )
      .single();

  void _apply(Map<String, dynamic> h) {
    _hamperId = h['id'];
    _boxId = h['box_type_id'];
    _items = List<Map<String, dynamic>>.from(h['hamper_items'] ?? [])
        .where((i) => i['products'] != null)
        .toList();
    if (!_msgLoaded) {
      _msg.text = h['message'] ?? '';
      _msgLoaded = true;
    }
  }

  Future<void> _init() async {
    try {
      final h = await _fetchHamper();
      final boxes = await _db
          .from('box_types')
          .select('id,name,price')
          .eq('is_active', true)
          .order('price');
      final cats = await _repo.categories();
      final prods = await _repo.products(categoryId: _cat, query: _search.text);
      if (!mounted) return;
      setState(() {
        _apply(h);
        _boxes = List<Map<String, dynamic>>.from(boxes);
        _cats = cats;
        _products = prods;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _reloadProducts() async {
    final prods = await _repo.products(categoryId: _cat, query: _search.text);
    if (mounted) setState(() => _products = prods);
  }

  Future<void> _toggle(Product p) async {
    final existing = _items
        .where((i) => i['products']['id'] == p.id)
        .firstOrNull;
    try {
      if (existing != null) {
        await _db.from('hamper_items').delete().eq('id', existing['id']);
      } else {
        await _db.from('hamper_items').insert({
          'hamper_id': _hamperId,
          'product_id': p.id,
          'quantity': 1,
        });
      }
      final h = await _fetchHamper();
      if (mounted) setState(() => _apply(h));
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _pickBox(String id) async {
    setState(() => _boxId = id);
    try {
      await _db
          .from('hampers')
          .update({'box_type_id': id})
          .eq('id', _hamperId!);
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _saveAndContinue() async {
    if (_items.isEmpty) {
      showMsg(context, 'Pilih minimal satu produk untuk hampers');
      return;
    }
    if (_boxId == null) {
      showMsg(context, 'Pilih jenis kotak hampers');
      return;
    }
    final m = _msg.text.trim();
    if (m.isNotEmpty && (m.length < 10 || m.length > 100)) {
      showMsg(context, 'Ucapan harus 10 sampai 100 karakter');
      return;
    }
    setState(() => _busy = true);
    try {
      await _db
          .from('hampers')
          .update({'box_type_id': _boxId, 'message': m.isEmpty ? null : m})
          .eq('id', _hamperId!);
      if (mounted) context.push('/checkout?mode=hamper');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int get _itemsTotal => _items.fold(
    0,
    (s, i) => s + (i['products']['price'] as int) * (i['quantity'] as int),
  );
  int get _boxPrice =>
      (_boxes.where((b) => b['id'] == _boxId).firstOrNull?['price'] as int?) ??
      0;
  String? get _boxName =>
      _boxes.where((b) => b['id'] == _boxId).firstOrNull?['name'] as String?;
  int get _storeCount =>
      _items.map((i) => i['products']['stores']?['name']).toSet().length;

  @override
  void dispose() {
    _search.dispose();
    _msg.dispose();
    super.dispose();
  }

  Widget _h(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: AppColors.green,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Custom Hampers'),
        actions: const [CartButton()],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Gagal memuat hampers\n$_error'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.peach,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.card_giftcard,
                          color: AppColors.orange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Custom Hampers',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                            Text(
                              '${_items.length} produk terpilih',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _reloadProducts(),
                  decoration: const InputDecoration(
                    hintText: 'Cari produk...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final c in [
                        {'id': null, 'name': 'Semua'},
                        ..._cats,
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c['name'] as String),
                            selected: _cat == c['id'],
                            selectedColor: AppColors.green,
                            labelStyle: TextStyle(
                              color: _cat == c['id']
                                  ? Colors.white
                                  : AppColors.green,
                            ),
                            onSelected: (_) {
                              _cat = c['id'] as String?;
                              _reloadProducts();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_products.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('Produk tidak ditemukan')),
                  ),
                for (final p in _products)
                  Builder(
                    builder: (_) {
                      final sel = _items.any(
                        (i) => i['products']['id'] == p.id,
                      );
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: sel
                                ? AppColors.green
                                : const Color(0xFFE0DACF),
                            width: sel ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 60,
                                height: 60,
                                child: p.imageUrl == null
                                    ? Container(
                                        color: AppColors.soft,
                                        child: const Icon(
                                          Icons.bakery_dining,
                                          color: AppColors.green,
                                        ),
                                      )
                                    : Image.network(
                                        p.imageUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) =>
                                            Container(color: AppColors.soft),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.green,
                                    ),
                                  ),
                                  Text(
                                    p.storeName,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  Text(
                                    rupiah(p.price),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.orange,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              onPressed: p.stock <= 0 ? null : () => _toggle(p),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(86, 36),
                                backgroundColor: sel
                                    ? AppColors.green
                                    : AppColors.peach,
                                foregroundColor: sel
                                    ? Colors.white
                                    : AppColors.orange,
                                elevation: 0,
                              ),
                              child: Text(
                                p.stock <= 0
                                    ? 'Habis'
                                    : (sel ? '✓ Dipilih' : 'Pilih'),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                if (_items.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.soft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${_items.length} produk dari $_storeCount toko berbeda.\nSemuanya akan dikemas menjadi satu hampers untukmu.',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                _h('Pilih Jenis Kotak'),
                SizedBox(
                  height: 100,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final b in _boxes)
                        GestureDetector(
                          onTap: () => _pickBox(b['id']),
                          child: Container(
                            width: 130,
                            margin: const EdgeInsets.only(right: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _boxId == b['id']
                                    ? AppColors.green
                                    : const Color(0xFFE0DACF),
                                width: _boxId == b['id'] ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.inventory_2_outlined,
                                  color: AppColors.orange,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  b['name'],
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  rupiah(b['price']),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.orange,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                _h('Custom Ucapan (opsional)'),
                TextField(
                  controller: _msg,
                  maxLines: 3,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    hintText:
                        'Tambahkan ucapan untuk hampers (10-100 karakter)',
                  ),
                ),
                _h('Preview Hampers'),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: _items.isEmpty
                      ? const Text(
                          'Belum ada produk. Pilih dari daftar di atas, atau dari keranjang lewat tombol "Atur Hampers".',
                          style: TextStyle(color: AppColors.muted),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Isi Hampers',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                            for (final i in _items)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(i['products']['name']),
                                    ),
                                    Text('x${i['quantity']}'),
                                  ],
                                ),
                              ),
                            const Divider(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Kemasan: ${_boxName ?? 'belum dipilih'}',
                                  ),
                                ),
                                Text(rupiah(_boxPrice)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Total (produk + kemasan)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  rupiah(_itemsTotal + _boxPrice),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.orange,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _busy ? null : _saveAndContinue,
                  child: const Text('Simpan & Lanjutkan →'),
                ),
                const SizedBox(height: 16),
              ],
            ),
    );
  }
}
