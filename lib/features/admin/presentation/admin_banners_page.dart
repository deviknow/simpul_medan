import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import 'admin_ui.dart';

class AdminBannersPage extends StatefulWidget {
  const AdminBannersPage({super.key});
  @override
  State<AdminBannersPage> createState() => _AdminBannersPageState();
}

class _AdminBannersPageState extends State<AdminBannersPage> with LiveReload<AdminBannersPage> {
  @override
  List<String> get liveTables => ['banners'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _f = _load();

  Future<List<Map<String, dynamic>>> _load() async =>
      List<Map<String, dynamic>>.from(
        await _db.from('banners').select().order('sort_order'),
      );

  void _reload() => setState(() => _f = _load());

  Future<void> _edit([Map<String, dynamic>? b]) async {
    final title = TextEditingController(text: (b?['title'] as String?) ?? '');
    final sub = TextEditingController(text: (b?['subtitle'] as String?) ?? '');
    final sort = TextEditingController(text: '${b?['sort_order'] ?? 0}');
    String? img = b?['image_url'] as String?;
    bool active = (b?['is_active'] as bool?) ?? true;
    final ok = await adminForm(
      context,
      title: b == null ? 'Tambah Banner' : 'Ubah Banner',
      fields: (setS) => [
        ImageField(
          url: img,
          bucket: 'banners',
          folder: 'banners',
          onUploaded: (u) => img = u,
        ),
        tf(title, 'Judul'),
        tf(sub, 'Teks pendukung', lines: 2),
        tf(sort, 'Urutan tampil', type: TextInputType.number),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Aktif'),
          value: active,
          onChanged: (v) => setS(() => active = v),
        ),
      ],
      onSave: () async {
        if (title.text.trim().isEmpty) return 'Judul wajib diisi';
        final s = int.tryParse(sort.text.trim());
        if (s == null) return 'Urutan harus berupa angka';
        final data = {
          'title': title.text.trim(),
          'subtitle': sub.text.trim().isEmpty ? null : sub.text.trim(),
          'image_url': img,
          'sort_order': s,
          'is_active': active,
        };
        if (b == null) {
          await _db.from('banners').insert(data);
        } else {
          await _db.from('banners').update(data).eq('id', b['id']);
        }
        return null;
      },
    );
    if (ok) _reload();
  }

  Future<void> _delete(Map<String, dynamic> b) async {
    if (!await confirmDialog(context, 'Hapus banner "${b['title']}"?')) return;
    try {
      await _db.from('banners').delete().eq('id', b['id']);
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
        label: const Text('Tambah Banner'),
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
            return const Center(child: Text('Belum ada banner'));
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
                        width: 96,
                        height: 56,
                        child: img == null || img.isEmpty
                            ? Container(color: AppColors.soft)
                            : Image.network(
                                img,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    Container(color: AppColors.soft),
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
                              b['title'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                            Text(
                              'Urutan ${b['sort_order']}  •  ${b['is_active'] == true ? 'Aktif' : 'Nonaktif'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.orange,
                      ),
                      onPressed: () => _delete(b),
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
