import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';

class AddressPage extends StatefulWidget {
  final bool selectMode;
  const AddressPage({super.key, this.selectMode = false});
  @override
  State<AddressPage> createState() => _AddressPageState();
}

class _AddressPageState extends State<AddressPage> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final d = await _db
        .from('addresses')
        .select()
        .order('is_default', ascending: false)
        .order('created_at');
    return List<Map<String, dynamic>>.from(d);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _add() async {
    final ok = await context.push<bool>('/addresses/form');
    if (ok == true) _reload();
  }

  Future<void> _delete(String id) async {
    try {
      await _db.from('addresses').delete().eq('id', id);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _makeDefault(String id) async {
    try {
      await _db.from('addresses').update({'is_default': true}).eq('id', id);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.selectMode ? 'Pilih Alamat' : 'Alamat Saya'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Alamat'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Gagal memuat alamat\n${snap.error}'));
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return const Center(
              child: Text('Belum ada alamat. Tambahkan dulu.'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final a = list[i];
              return GestureDetector(
                onTap: widget.selectMode ? () => context.pop(a['id']) : null,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            a['recipient_name'],
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.green,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.soft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              a['label'],
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          if (a['is_default'] == true) ...[
                            const SizedBox(width: 6),
                            const Text(
                              'Utama',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.orange,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        a['phone'],
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${a['street']}${a['district'] == null ? '' : ', ${a['district']}'}, ${a['city']}, ${a['province']} ${a['postal_code'] ?? ''}',
                      ),
                      Row(
                        children: [
                          if (a['is_default'] != true)
                            TextButton(
                              onPressed: () => _makeDefault(a['id']),
                              child: const Text('Jadikan utama'),
                            ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => _delete(a['id']),
                            child: const Text(
                              'Hapus',
                              style: TextStyle(color: AppColors.orange),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
