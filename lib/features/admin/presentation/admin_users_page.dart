import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});
  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> with LiveReload<AdminUsersPage> {
  @override
  List<String> get liveTables => ['profiles'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  final _q = TextEditingController();
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final d = await _db
        .from('profiles')
        .select('id,full_name,phone,role,is_active')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(d);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _edit(Map<String, dynamic> u) async {
    if (u['id'] == _db.auth.currentUser!.id) {
      showMsg(context, 'Akun sendiri tidak bisa diubah dari sini');
      return;
    }
    String role = u['role'];
    bool active = u['is_active'] == true;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(u['full_name'] == '' ? 'Pengguna' : u['full_name']),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const [
                  DropdownMenuItem(value: 'customer', child: Text('Customer')),
                  DropdownMenuItem(value: 'partner', child: Text('Mitra')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: (v) => setS(() => role = v!),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Akun aktif'),
                value: active,
                onChanged: (v) => setS(() => active = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (go != true) return;
    try {
      await _db.rpc(
        'admin_set_user',
        params: {'p_id': u['id'], 'p_role': role, 'p_active': active},
      );
      if (mounted) showMsg(context, 'Pengguna diperbarui');
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const roleLabel = {
      'customer': 'Customer',
      'partner': 'Mitra',
      'admin': 'Admin',
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _q,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Cari nama pengguna...',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done && !snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError)
                return Center(child: Text('Gagal memuat\n${snap.error}'));
              final k = _q.text.trim().toLowerCase();
              final list = snap.data!
                  .where(
                    (u) =>
                        k.isEmpty ||
                        '${u['full_name']}'.toLowerCase().contains(k),
                  )
                  .toList();
              if (list.isEmpty)
                return const Center(child: Text('Pengguna tidak ditemukan'));
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _future;
                },
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final u = list[i];
                    return GestureDetector(
                      onTap: () => _edit(u),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u['full_name'] == ''
                                        ? '(tanpa nama)'
                                        : u['full_name'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.green,
                                    ),
                                  ),
                                  Text(
                                    u['phone'] ?? '-',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  roleLabel[u['role']] ?? u['role'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.orange,
                                  ),
                                ),
                                Text(
                                  u['is_active'] == true ? 'Aktif' : 'Nonaktif',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: u['is_active'] == true
                                        ? AppColors.muted
                                        : Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
