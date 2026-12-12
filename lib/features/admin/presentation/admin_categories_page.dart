import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import 'admin_ui.dart';

class AdminCategoriesPage extends StatefulWidget {
  const AdminCategoriesPage({super.key});
  @override
  State<AdminCategoriesPage> createState() => _AdminCategoriesPageState();
}

class _AdminCategoriesPageState extends State<AdminCategoriesPage> with LiveReload<AdminCategoriesPage> {
  @override
  List<String> get liveTables => ['categories'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _f = _load();

  Future<List<Map<String, dynamic>>> _load() async =>
      List<Map<String, dynamic>>.from(
        await _db.from('categories').select().order('sort_order'),
      );

  void _reload() => setState(() => _f = _load());

  Future<void> _edit([Map<String, dynamic>? c]) async {
    final name = TextEditingController(text: (c?['name'] as String?) ?? '');
    final sort = TextEditingController(text: '${c?['sort_order'] ?? 0}');
    bool active = (c?['is_active'] as bool?) ?? true;
    final ok = await adminForm(
      context,
      title: c == null ? 'Tambah Kategori' : 'Ubah Kategori',
      fields: (setS) => [
        tf(name, 'Nama kategori'),
        tf(sort, 'Urutan tampil', type: TextInputType.number),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Aktif'),
          value: active,
          onChanged: (v) => setS(() => active = v),
        ),
      ],
      onSave: () async {
        final n = name.text.trim();
        if (n.length < 2) return 'Nama minimal 2 karakter';
        final s = int.tryParse(sort.text.trim());
        if (s == null) return 'Urutan harus berupa angka';
        final data = {'name': n, 'sort_order': s, 'is_active': active};
        if (c == null) {
          await _db.from('categories').insert({...data, 'slug': slugify(n)});
        } else {
          await _db.from('categories').update(data).eq('id', c['id']);
        }
        return null;
      },
    );
    if (ok) _reload();
  }

  Future<void> _toggle(Map<String, dynamic> c, bool v) async {
    try {
      await _db.from('categories').update({'is_active': v}).eq('id', c['id']);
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
        label: const Text('Tambah Kategori'),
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
            return const Center(child: Text('Belum ada kategori'));
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final c = list[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _edit(c),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c['name'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                            Text(
                              'Urutan ${c['sort_order']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: c['is_active'] == true,
                      activeThumbColor: AppColors.green,
                      onChanged: (v) => _toggle(c, v),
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
