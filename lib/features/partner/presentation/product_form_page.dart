import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../data/partner_repo.dart';

class _Pick {
  final XFile file;
  final Uint8List bytes;
  _Pick(this.file, this.bytes);
}

class ProductFormPage extends StatefulWidget {
  final String storeId;
  final Map<String, dynamic>? product;
  const ProductFormPage({super.key, required this.storeId, this.product});
  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _db = Supabase.instance.client;
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  final _stock = TextEditingController();
  final _specs = TextEditingController();
  String? _catId;
  bool _active = true, _busy = false;
  List<Map<String, dynamic>> _cats = [];
  final List<Map<String, dynamic>> _images = [];
  final List<_Pick> _picks = [];

  bool get _edit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      _name.text = p['name'];
      _desc.text = p['description'] ?? '';
      _price.text = '${p['price']}';
      _stock.text = '${p['stock']}';
      _catId = p['category_id'];
      _active = p['is_active'] == true;
      final sp = Map<String, dynamic>.from(p['specs'] ?? {});
      _specs.text = sp.entries.map((e) => '${e.key}: ${e.value}').join('\n');
      _images.addAll(
        List<Map<String, dynamic>>.from(p['product_images'])..sort(
          (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
        ),
      );
    }
    _db.from('categories').select('id,name').order('sort_order').then((c) {
      if (mounted) setState(() => _cats = List<Map<String, dynamic>>.from(c));
    });
  }

  Future<void> _pick() async {
    final files = await ImagePicker().pickMultiImage(
      maxWidth: 1000,
      imageQuality: 80,
    );
    for (final f in files) {
      _picks.add(_Pick(f, await f.readAsBytes()));
    }
    if (mounted) setState(() {});
  }

  Future<void> _removeExisting(Map<String, dynamic> img) async {
    try {
      await _db.from('product_images').delete().eq('id', img['id']);
      setState(() => _images.remove(img));
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Map<String, dynamic> _parseSpecs() {
    final m = <String, dynamic>{};
    for (final line in _specs.text.split('\n')) {
      final i = line.indexOf(':');
      if (i > 0 && line.substring(i + 1).trim().isNotEmpty) {
        m[line.substring(0, i).trim()] = line.substring(i + 1).trim();
      }
    }
    return m;
  }

  Future<void> _save() async {
    final price = int.tryParse(_price.text.trim());
    final stock = int.tryParse(_stock.text.trim());
    if (_name.text.trim().length < 2)
      return showMsg(context, 'Nama produk wajib diisi');
    if (_catId == null) return showMsg(context, 'Pilih kategori');
    if (price == null || price < 0)
      return showMsg(context, 'Harga harus angka (tanpa titik)');
    if (stock == null || stock < 0)
      return showMsg(context, 'Stok harus angka 0 atau lebih');
    setState(() => _busy = true);
    try {
      final data = {
        'category_id': _catId,
        'name': _name.text.trim(),
        'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        'price': price,
        'stock': stock,
        'is_active': _active,
        'specs': _parseSpecs(),
      };
      String pid;
      if (_edit) {
        pid = widget.product!['id'];
        await _db.from('products').update(data).eq('id', pid);
      } else {
        final r = await _db
            .from('products')
            .insert({...data, 'store_id': widget.storeId})
            .select('id')
            .single();
        pid = r['id'];
      }
      var order = _images.length;
      for (final p in _picks) {
        final url = await PartnerRepo.upload(
          'product-images',
          widget.storeId,
          p.file,
        );
        await _db.from('product_images').insert({
          'product_id': pid,
          'url': url,
          'sort_order': order++,
        });
      }
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } on StorageException catch (e) {
      if (mounted) showMsg(context, 'Upload foto gagal: ${e.message}');
    } catch (e) {
      if (mounted) showMsg(context, '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _price, _stock, _specs]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _f(
    TextEditingController c,
    String l, {
    TextInputType? t,
    int lines = 1,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: c,
      keyboardType: t,
      maxLines: lines,
      decoration: InputDecoration(labelText: l, hintText: hint),
    ),
  );

  Widget _thumb(Widget img, VoidCallback onX) => Stack(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(width: 90, height: 90, child: img),
      ),
      Positioned(
        top: 2,
        right: 2,
        child: InkWell(
          onTap: onX,
          child: const CircleAvatar(
            radius: 11,
            backgroundColor: Colors.black54,
            child: Icon(Icons.close, size: 14, color: Colors.white),
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_edit ? 'Ubah Produk' : 'Tambah Produk')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _f(_name, 'Nama produk'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: DropdownButtonFormField<String>(
                    value: _catId,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: [
                      for (final c in _cats)
                        DropdownMenuItem(
                          value: c['id'] as String,
                          child: Text(c['name']),
                        ),
                    ],
                    onChanged: (v) => setState(() => _catId = v),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _f(_price, 'Harga (Rp)', t: TextInputType.number),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _f(_stock, 'Stok', t: TextInputType.number),
                    ),
                  ],
                ),
                _f(_desc, 'Deskripsi', lines: 4),
                _f(
                  _specs,
                  'Spesifikasi (satu per baris)',
                  lines: 4,
                  hint: 'Berat: 500 gram\nKemasan: Box karton',
                ),
                const Text(
                  'Foto produk (maks 1 MB per foto)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in _images)
                      _thumb(
                        Image.network(
                          i['url'],
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              Container(color: AppColors.soft),
                        ),
                        () => _removeExisting(i),
                      ),
                    for (final p in _picks)
                      _thumb(
                        Image.memory(p.bytes, fit: BoxFit.cover),
                        () => setState(() => _picks.remove(p)),
                      ),
                    InkWell(
                      onTap: _pick,
                      child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: AppColors.soft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.add_a_photo_outlined,
                          color: AppColors.green,
                        ),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Produk aktif (tampil di katalog)'),
                  value: _active,
                  activeColor: AppColors.green,
                  onChanged: (v) => setState(() => _active = v),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Simpan Produk'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
