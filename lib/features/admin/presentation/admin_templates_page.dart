import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import 'admin_ui.dart';
import 'live_reload.dart';

class AdminTemplatesPage extends StatefulWidget {
  const AdminTemplatesPage({super.key});
  @override
  State<AdminTemplatesPage> createState() => _AdminTemplatesPageState();
}

class _AdminTemplatesPageState extends State<AdminTemplatesPage>
    with LiveReload<AdminTemplatesPage> {
  @override
  List<String> get liveTables => [
    'hamper_templates',
    'hamper_template_items',
    'box_types',
    'products',
  ];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _f = _load();

  Future<List<Map<String, dynamic>>> _load() async =>
      List<Map<String, dynamic>>.from(
        await _db
            .from('hamper_templates')
            .select(
              'id,name,description,image_url,is_active,box_type_id,box_types(name,price),hamper_template_items(quantity,products(price))',
            ),
      );

  void _reload() => setState(() => _f = _load());

  Future<void> _open([Map<String, dynamic>? t]) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => TemplateFormPage(template: t)),
    );
    if (ok == true) _reload();
  }

  Future<void> _toggle(Map<String, dynamic> t, bool v) async {
    try {
      await _db
          .from('hamper_templates')
          .update({'is_active': v})
          .eq('id', t['id']);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    if (!await confirmDialog(context, 'Hapus template "${t['name']}"?')) return;
    try {
      await _db.from('hamper_templates').delete().eq('id', t['id']);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Template'),
        onPressed: () => _open(),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done && !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError)
            return Center(child: Text('Gagal memuat\n${snap.error}'));
          final list = snap.data!;
          if (list.isEmpty)
            return const Center(child: Text('Belum ada template hampers'));
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final t = list[i];
              final img = t['image_url'] as String?;
              final items = List<Map<String, dynamic>>.from(
                t['hamper_template_items'] ?? [],
              );
              int total = (t['box_types']?['price'] as int?) ?? 0;
              for (final it in items) {
                total +=
                    (it['quantity'] as int) *
                    ((it['products']?['price'] as int?) ?? 0);
              }
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: img == null || img.isEmpty
                            ? Container(
                                color: AppColors.peach,
                                child: const Icon(
                                  Icons.card_giftcard,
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
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => _open(t),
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
                              '${items.length} produk  •  Kotak ${t['box_types']?['name'] ?? '-'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                            Text(
                              rupiah(total),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.orange,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: t['is_active'] == true,
                      activeThumbColor: AppColors.green,
                      onChanged: (v) => _toggle(t, v),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.orange,
                      ),
                      onPressed: () => _delete(t),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class TemplateFormPage extends StatefulWidget {
  final Map<String, dynamic>? template;
  const TemplateFormPage({super.key, this.template});
  @override
  State<TemplateFormPage> createState() => _TemplateFormPageState();
}

class _TemplateFormPageState extends State<TemplateFormPage> {
  final _db = Supabase.instance.client;
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _search = TextEditingController();
  String? _boxId, _img, _error;
  bool _active = true, _loading = true, _busy = false;
  List<Map<String, dynamic>> _boxes = [], _products = [];
  final Map<String, int> _sel = {};

  bool get _edit => widget.template != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _boxes = List<Map<String, dynamic>>.from(
        await _db.from('box_types').select('id,name,price').order('price'),
      );
      _products = List<Map<String, dynamic>>.from(
        await _db
            .from('products')
            .select('id,name,price,is_active,stores(name)')
            .order('name'),
      );
      final t = widget.template;
      if (t != null) {
        _name.text = t['name'];
        _desc.text = (t['description'] as String?) ?? '';
        _boxId = t['box_type_id'];
        _img = t['image_url'] as String?;
        _active = t['is_active'] == true;
        final items = await _db
            .from('hamper_template_items')
            .select('product_id,quantity')
            .eq('template_id', t['id']);
        for (final i in items) {
          _sel[i['product_id']] = i['quantity'];
        }
      }
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 3)
      return showMsg(context, 'Nama template minimal 3 karakter');
    if (_boxId == null) return showMsg(context, 'Pilih jenis kotak');
    if (_sel.isEmpty) return showMsg(context, 'Pilih minimal satu produk');
    setState(() => _busy = true);
    try {
      final data = {
        'name': _name.text.trim(),
        'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        'box_type_id': _boxId,
        'image_url': _img,
        'is_active': _active,
      };
      String id;
      if (_edit) {
        id = widget.template!['id'];
        await _db.from('hamper_templates').update(data).eq('id', id);
        await _db.from('hamper_template_items').delete().eq('template_id', id);
      } else {
        final r = await _db
            .from('hamper_templates')
            .insert(data)
            .select('id')
            .single();
        id = r['id'];
      }
      await _db.from('hamper_template_items').insert([
        for (final e in _sel.entries)
          {'template_id': id, 'product_id': e.key, 'quantity': e.value},
      ]);
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = _search.text.trim().toLowerCase();
    final shown = _products
        .where((p) => k.isEmpty || '${p['name']}'.toLowerCase().contains(k))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(_edit ? 'Ubah Template' : 'Tambah Template')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Gagal memuat\n$_error'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    ImageField(
                      url: _img,
                      bucket: 'banners',
                      folder: 'templates',
                      onUploaded: (u) => _img = u,
                    ),
                    tf(_name, 'Nama template'),
                    tf(_desc, 'Deskripsi (opsional)', lines: 2),
                    const Text(
                      'Jenis kotak',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final b in _boxes)
                          ChoiceChip(
                            label: Text('${b['name']} • ${rupiah(b['price'])}'),
                            selected: _boxId == b['id'],
                            selectedColor: AppColors.green,
                            labelStyle: TextStyle(
                              color: _boxId == b['id']
                                  ? Colors.white
                                  : AppColors.green,
                            ),
                            onSelected: (_) => setState(() => _boxId = b['id']),
                          ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktif (tampil di Home)'),
                      value: _active,
                      onChanged: (v) => setState(() => _active = v),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Isi template (${_sel.length} produk dipilih)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Cari produk...',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final p in shown)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _sel.containsKey(p['id']),
                              activeColor: AppColors.green,
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _sel[p['id']] = 1;
                                } else {
                                  _sel.remove(p['id']);
                                }
                              }),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${p['name']}${p['is_active'] == true ? '' : ' (nonaktif)'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${p['stores']?['name'] ?? '-'} • ${rupiah(p['price'])}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_sel.containsKey(p['id'])) ...[
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: _sel[p['id']]! > 1
                                    ? () => setState(
                                        () =>
                                            _sel[p['id']] = _sel[p['id']]! - 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text('${_sel[p['id']]}'),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => setState(
                                  () => _sel[p['id']] = _sel[p['id']]! + 1,
                                ),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _busy ? null : _save,
                      child: const Text('Simpan Template'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
