import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import 'admin_ui.dart';

class AdminBoxesPage extends StatefulWidget {
  const AdminBoxesPage({super.key});
  @override
  State<AdminBoxesPage> createState() => _AdminBoxesPageState();
}

class _AdminBoxesPageState extends State<AdminBoxesPage> with LiveReload<AdminBoxesPage> {
  @override
  List<String> get liveTables => ['box_types'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _f = _load();

  Future<List<Map<String, dynamic>>> _load() async =>
      List<Map<String, dynamic>>.from(
        await _db.from('box_types').select().order('price'),
      );

  void _reload() => setState(() => _f = _load());

  Future<void> _edit([Map<String, dynamic>? b]) async {
    final name = TextEditingController(text: (b?['name'] as String?) ?? '');
    final price = TextEditingController(text: b == null ? '' : '${b['price']}');
    String? img = b?['image_url'] as String?;
    bool active = (b?['is_active'] as bool?) ?? true;
    final ok = await adminForm(
      context,
      title: b == null ? 'Tambah Kotak Hampers' : 'Ubah Kotak Hampers',
      fields: (setS) => [
        ImageField(
          url: img,
          bucket: 'banners',
          folder: 'boxes',
          onUploaded: (u) => img = u,
        ),
        tf(name, 'Nama kotak'),
        tf(price, 'Harga kemasan (Rp)', type: TextInputType.number),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Aktif (tampil di wizard hampers)'),
          value: active,
          onChanged: (v) => setS(() => active = v),
        ),
      ],
      onSave: () async {
        if (name.text.trim().length < 2) return 'Nama minimal 2 karakter';
        final p = int.tryParse(price.text.trim());
        if (p == null || p < 0) return 'Harga harus angka 0 atau lebih';
        final data = {
          'name': name.text.trim(),
          'price': p,
          'image_url': img,
          'is_active': active,
        };
        if (b == null) {
          await _db.from('box_types').insert(data);
        } else {
          await _db.from('box_types').update(data).eq('id', b['id']);
        }
        return null;
      },
    );
    if (ok) _reload();
  }

  Future<void> _toggle(Map<String, dynamic> b, bool v) async {
    try {
      await _db.from('box_types').update({'is_active': v}).eq('id', b['id']);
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
        label: const Text('Tambah Kotak'),
        onPressed: () => _edit(),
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
            return const Center(child: Text('Belum ada kotak hampers'));
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final b = list[i];
              final img = b['image_url'] as String?;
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
                                  Icons.inventory_2_outlined,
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
                        onTap: () => _edit(b),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b['name'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                            Text(
                              rupiah(b['price']),
                              style: const TextStyle(color: AppColors.orange),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: b['is_active'] == true,
                      activeThumbColor: AppColors.green,
                      onChanged: (v) => _toggle(b, v),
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
