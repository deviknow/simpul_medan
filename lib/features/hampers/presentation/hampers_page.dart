import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/cart_button.dart';
import '../../cart/logic/cart_provider.dart';
import '../../catalog/data/catalog_repository.dart';

class HampersPage extends StatefulWidget {
  /// true = dibuka dari tab Hampers (draf lama direset). false = dari keranjang/template.
  final bool fresh;
  const HampersPage({super.key, this.fresh = true});
  @override
  State<HampersPage> createState() => _HampersPageState();
}

class _HampersPageState extends State<HampersPage> {
  final _db = Supabase.instance.client;
  final _repo = CatalogRepository();
  final _search = TextEditingController();
  final _msg = TextEditingController();
  static const _steps = ['Produk', 'Kotak', 'Ucapan', 'Preview'];
  static const _pSel =
      'id,name,price,stock,category_id,stores(name),product_images(url,sort_order)';

  int _step = 0;
  String? _hamperId, _boxId, _cat, _error;
  List<Map<String, dynamic>> _items = [], _cart = [], _boxes = [], _cats = [];
  bool _loading = true, _busy = false, _msgLoaded = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _fetchAll() async {
    final h = await _db
        .from('hampers')
        .select(
          'id,box_type_id,message,hamper_items(id,quantity,products($_pSel))',
        )
        .single();
    final c = await _db
        .from('cart_items')
        .select('quantity,products($_pSel)')
        .order('created_at');
    _hamperId = h['id'];
    _boxId = h['box_type_id'];
    _items = List<Map<String, dynamic>>.from(h['hamper_items'] ?? [])
        .where((i) => i['products'] != null)
        .toList();
    _cart = List<Map<String, dynamic>>.from(c)
        .where((i) => i['products'] != null)
        .toList();
    if (!_msgLoaded) {
      _msg.text = h['message'] ?? '';
      _msgLoaded = true;
    }
  }

  Future<void> _init() async {
    try {
      if (widget.fresh) await _db.rpc('hamper_reset');
      await _fetchAll();
      final boxes = await _db
          .from('box_types')
          .select('id,name,price,image_url')
          .eq('is_active', true)
          .order('price');
      final cats = await _repo.categories();
      if (!mounted) return;
      context.read<CartProvider>().refresh();
      setState(() {
        _boxes = List<Map<String, dynamic>>.from(boxes);
        _cats = cats;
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

  Future<void> _reload() async {
    await _fetchAll();
    if (!mounted) return;
    context.read<CartProvider>().refresh();
    setState(() {});
  }

  String? _imgOf(Map p) {
    final l = List<Map<String, dynamic>>.from(p['product_images'] ?? []);
    if (l.isEmpty) return null;
    l.sort(
      (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
    );
    return l.first['url'];
  }

  List<Map<String, dynamic>> get _pool {
    final out = <Map<String, dynamic>>[];
    final ids = <String>{};
    for (final i in _items) {
      out.add({'p': i['products'], 'item': i});
      ids.add(i['products']['id']);
    }
    for (final c in _cart) {
      final p = c['products'];
      if (ids.contains(p['id'])) continue;
      out.add({'p': p, 'item': null, 'cartQty': c['quantity']});
    }
    final k = _search.text.trim().toLowerCase();
    return out.where((e) {
      final p = e['p'];
      if (_cat != null && p['category_id'] != _cat) return false;
      return k.isEmpty || '${p['name']}'.toLowerCase().contains(k);
    }).toList();
  }

  Future<void> _toggle(
    Map<String, dynamic> p,
    Map<String, dynamic>? item,
  ) async {
    try {
      await _db.rpc(
        item == null ? 'hamper_pick' : 'hamper_unpick',
        params: {'p_product_id': p['id']},
      );
      await _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _setQty(Map<String, dynamic> item, int q) async {
    final stock = item['products']['stock'] as int;
    if (q < 1) return;
    if (q > stock) return showMsg(context, 'Stok hanya tersisa $stock');
    try {
      await _db
          .from('hamper_items')
          .update({'quantity': q})
          .eq('id', item['id']);
      await _reload();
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

  String? _msgError() {
    final m = _msg.text.trim();
    if (m.isNotEmpty && (m.length < 10 || m.length > 100)) {
      return 'Ucapan harus 10 sampai 100 karakter (atau kosongkan)';
    }
    return null;
  }

  Future<void> _saveMessage() async {
    final m = _msg.text.trim();
    await _db
        .from('hampers')
        .update({'message': m.isEmpty ? null : m})
        .eq('id', _hamperId!);
  }

  Future<void> _next() async {
    if (_step == 0 && _items.isEmpty) {
      return showMsg(context, 'Pilih minimal satu produk');
    }
    if (_step == 1 && _boxId == null) {
      return showMsg(context, 'Pilih jenis kotak');
    }
    if (_step == 2) {
      final err = _msgError();
      if (err != null) return showMsg(context, err);
      try {
        await _saveMessage();
      } on PostgrestException catch (e) {
        if (mounted) showMsg(context, e.message);
        return;
      }
    }
    if (_step < 3) {
      setState(() => _step++);
      return;
    }
    setState(() => _busy = true);
    try {
      await _saveMessage();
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
  Map<String, dynamic>? get _box =>
      _boxes.where((b) => b['id'] == _boxId).firstOrNull;
  int get _boxPrice => (_box?['price'] as int?) ?? 0;
  List<String> get _storeNames => _items
      .map((i) => (i['products']['stores']?['name'] ?? '') as String)
      .toSet()
      .toList();

  @override
  void dispose() {
    _search.dispose();
    _msg.dispose();
    super.dispose();
  }

  Widget _indicator() => Container(
    color: Colors.white,
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
    child: Row(
      children: [
        for (var i = 0; i < _steps.length; i++)
          Expanded(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: i <= _step
                      ? AppColors.green
                      : AppColors.soft,
                  child: i < _step
                      ? const Icon(Icons.check, size: 15, color: Colors.white)
                      : Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: i == _step ? Colors.white : AppColors.muted,
                          ),
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  _steps[i],
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: i == _step ? FontWeight.w800 : FontWeight.w400,
                    color: i <= _step ? AppColors.green : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _storeStrip() {
    final names = _storeNames;
    if (_items.isEmpty) return const SizedBox();
    const colors = [
      Color(0xFFD9D9D9),
      Color(0xFFA8D5BA),
      Color(0xFFE8A33D),
      Color(0xFFF2C6B4),
    ];
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (var i = 0; i < names.length && i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: CircleAvatar(
                radius: 14,
                backgroundColor: colors[i],
                child: Text(
                  names[i].isEmpty ? '?' : names[i][0].toUpperCase(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${_items.length} produk dari ${names.length} toko berbeda.\nSemuanya dikemas menjadi satu hampers untukmu.',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepProducts() {
    final empty = _items.isEmpty && _cart.isEmpty;
    if (empty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.shopping_bag_outlined,
                size: 64,
                color: AppColors.muted,
              ),
              const SizedBox(height: 10),
              const Text(
                'Keranjangmu masih kosong',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tambahkan produk ke keranjang dulu, lalu kembali ke sini untuk menyusun hampers.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 46),
                ),
                onPressed: () => context.go('/catalog'),
                child: const Text('Belanja di Katalog'),
              ),
            ],
          ),
        ),
      );
    }
    final pool = _pool;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Cari di keranjang...',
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
                      color: _cat == c['id'] ? Colors.white : AppColors.green,
                    ),
                    onSelected: (_) =>
                        setState(() => _cat = c['id'] as String?),
                  ),
                ),
            ],
          ),
        ),
        _storeStrip(),
        const SizedBox(height: 10),
        if (pool.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Tidak ada produk yang cocok')),
          ),
        for (final e in pool)
          Builder(
            builder: (_) {
              final p = e['p'] as Map<String, dynamic>;
              final item = e['item'] as Map<String, dynamic>?;
              final sel = item != null;
              final img = _imgOf(p);
              final out = (p['stock'] as int) <= 0;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: sel ? AppColors.green : const Color(0xFFE0DACF),
                    width: sel ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 62,
                        height: 62,
                        child: img == null
                            ? Container(
                                color: AppColors.soft,
                                child: const Icon(
                                  Icons.bakery_dining,
                                  color: AppColors.green,
                                ),
                              )
                            : Image.network(
                                img,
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
                            p['name'],
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.green,
                            ),
                          ),
                          Text(
                            p['stores']?['name'] ?? '',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                          Text(
                            rupiah(p['price']),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (sel)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: item['quantity'] > 1
                                ? () => _setQty(item, item['quantity'] - 1)
                                : () => _toggle(p, item),
                            icon: Icon(
                              item['quantity'] > 1
                                  ? Icons.remove_circle_outline
                                  : Icons.delete_outline,
                              color: AppColors.green,
                            ),
                          ),
                          Text(
                            '${item['quantity']}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                _setQty(item, item['quantity'] + 1),
                            icon: const Icon(
                              Icons.add_circle_outline,
                              color: AppColors.green,
                            ),
                          ),
                        ],
                      )
                    else
                      ElevatedButton(
                        onPressed: out ? null : () => _toggle(p, null),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(76, 36),
                          backgroundColor: AppColors.peach,
                          foregroundColor: AppColors.orange,
                          elevation: 0,
                        ),
                        child: Text(
                          out ? 'Habis' : 'Pilih',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Ingin produk lain? Tambahkan dulu ke keranjang dari Katalog.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _stepBoxes() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'Pilih jenis kotak untuk hampersmu',
        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.green),
      ),
      const SizedBox(height: 12),
      if (_boxes.isEmpty) const Text('Belum ada jenis kotak tersedia'),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisExtent: 190,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _boxes.length,
        itemBuilder: (_, i) {
          final b = _boxes[i];
          final sel = _boxId == b['id'];
          final img = b['image_url'] as String?;
          return GestureDetector(
            onTap: () => _pickBox(b['id']),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: sel ? AppColors.green : const Color(0xFFE0DACF),
                  width: sel ? 2.5 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        img == null || img.isEmpty
                            ? Container(
                                color: AppColors.peach,
                                child: const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 44,
                                  color: AppColors.orange,
                                ),
                              )
                            : Image.network(
                                img,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    Container(color: AppColors.peach),
                              ),
                        if (sel)
                          const Positioned(
                            top: 8,
                            right: 8,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: AppColors.green,
                              child: Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Text(
                          b['name'],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          rupiah(b['price']),
                          style: const TextStyle(
                            color: AppColors.orange,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ],
  );

  Widget _stepMessage() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'Tambahkan ucapan (opsional)',
        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.green),
      ),
      const SizedBox(height: 4),
      const Text(
        'Ucapanmu dicetak pada kartu di dalam hampers.',
        style: TextStyle(fontSize: 12, color: AppColors.muted),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _msg,
        maxLines: 4,
        maxLength: 100,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          hintText: 'Contoh: Untuk keluarga tersayang, oleh-oleh dari Medan',
        ),
      ),
      Text(
        _msg.text.trim().isEmpty
            ? 'Boleh dikosongkan'
            : '${_msg.text.trim().length}/100 karakter (minimal 10)',
        style: const TextStyle(fontSize: 12, color: AppColors.muted),
      ),
    ],
  );

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            fontSize: bold ? 17 : 14,
            color: color,
          ),
        ),
      ],
    ),
  );

  Widget _stepPreview() {
    final img = _box?['image_url'] as String?;
    final m = _msg.text.trim();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 150,
                width: double.infinity,
                child: img == null || img.isEmpty
                    ? Container(
                        color: AppColors.peach,
                        child: const Icon(
                          Icons.card_giftcard,
                          size: 56,
                          color: AppColors.orange,
                        ),
                      )
                    : Image.network(
                        img,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Container(color: AppColors.peach),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _box?['name'] ?? '-',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Isi hampers',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.green,
                      ),
                    ),
                    for (final i in _items)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${i['products']['name']}  (${i['products']['stores']?['name'] ?? ''})',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Text('x${i['quantity']}'),
                          ],
                        ),
                      ),
                    if (m.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.cream,
                          borderRadius: BorderRadius.circular(12),
                          border: const Border(
                            left: BorderSide(color: AppColors.orange, width: 3),
                          ),
                        ),
                        child: Text(
                          '“$m”',
                          style: const TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              _row('Produk (${_items.length} jenis)', rupiah(_itemsTotal)),
              _row('Kemasan', rupiah(_boxPrice)),
              const Divider(height: 18),
              _row(
                'Total hampers',
                rupiah(_itemsTotal + _boxPrice),
                bold: true,
                color: AppColors.orange,
              ),
              const SizedBox(height: 4),
              const Text(
                'Ongkos kirim dan voucher dihitung di langkah pembayaran.',
                style: TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartEmpty =
        !_loading && _error == null && _items.isEmpty && _cart.isEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Custom Hampers'),
        actions: const [CartButton()],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Gagal memuat hampers\n$_error'))
          : Column(
              children: [
                _indicator(),
                Expanded(
                  child: switch (_step) {
                    0 => _stepProducts(),
                    1 => _stepBoxes(),
                    2 => _stepMessage(),
                    _ => _stepPreview(),
                  },
                ),
              ],
            ),
      bottomNavigationBar: (_loading || _error != null || cartEmpty)
          ? null
          : Container(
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
                    if (_step > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(90, 50),
                            foregroundColor: AppColors.green,
                            side: const BorderSide(color: AppColors.green),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => setState(() => _step--),
                          child: const Text('Kembali'),
                        ),
                      ),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _busy ? null : _next,
                        child: Text(
                          _step == 3
                              ? 'Lanjut ke Pembayaran • ${rupiah(_itemsTotal + _boxPrice)}'
                              : 'Lanjut • ${_items.length} produk',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
