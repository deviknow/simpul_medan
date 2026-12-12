import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';

class AdminApplicationsPage extends StatefulWidget {
  final VoidCallback onChanged;
  const AdminApplicationsPage({super.key, required this.onChanged});
  @override
  State<AdminApplicationsPage> createState() => _AdminApplicationsPageState();
}

class _AdminApplicationsPageState extends State<AdminApplicationsPage> with LiveReload<AdminApplicationsPage> {
  @override
  List<String> get liveTables => ['stores'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  String _filter = 'pending';
  late Future<List<Map<String, dynamic>>> _future = _load();

  static const _filters = {
    'pending': 'Menunggu',
    'approved': 'Disetujui',
    'rejected': 'Ditolak',
  };

  Future<List<Map<String, dynamic>>> _load() async {
    final d = await _db
        .from('stores')
        .select(
          'id,name,description,city,address,phone,product_type,social_link,status,review_note,applied_at,profiles(full_name,phone)',
        )
        .eq('status', _filter)
        .order('applied_at', ascending: false);
    return List<Map<String, dynamic>>.from(d);
  }

  void _reload() => setState(() => _future = _load());

  Widget _kv(String k, String? v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            k,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ),
        Expanded(child: Text((v == null || v.isEmpty) ? '-' : v)),
      ],
    ),
  );

  Future<String?> _askNote() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Alasan penolakan'),
        content: TextField(
          controller: c,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Jelaskan alasannya kepada calon mitra',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
    final text = c.text.trim();
    c.dispose();
    if (ok != true) return null;
    if (text.length < 5) {
      if (mounted) showMsg(context, 'Alasan minimal 5 karakter');
      return null;
    }
    return text;
  }

  Future<void> _review(
    Map<String, dynamic> s,
    bool approve,
    String? note,
  ) async {
    try {
      await _db.rpc(
        'admin_review_store',
        params: {'p_store_id': s['id'], 'p_approve': approve, 'p_note': note},
      );
      if (mounted) {
        showMsg(context, approve ? 'Mitra disetujui' : 'Pengajuan ditolak');
      }
      _reload();
      widget.onChanged();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _detail(Map<String, dynamic> s) async {
    final pending = s['status'] == 'pending';
    final owner = s['profiles'] as Map<String, dynamic>?;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s['name']),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _kv('Pemilik', owner?['full_name']),
              _kv('Telepon', s['phone']),
              _kv('Jenis produk', s['product_type']),
              _kv('Kota', s['city']),
              _kv('Alamat', s['address']),
              _kv('Deskripsi', s['description']),
              _kv('Sosial media', s['social_link']),
              _kv(
                'Diajukan',
                s['applied_at'] == null ? null : tgl(s['applied_at']),
              ),
              if (s['review_note'] != null) _kv('Catatan', s['review_note']),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          if (pending) ...[
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'reject'),
              child: const Text('Tolak', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
              onPressed: () => Navigator.pop(ctx, 'approve'),
              child: const Text('Setujui'),
            ),
          ],
        ],
      ),
    );
    if (action == 'approve') await _review(s, true, null);
    if (action == 'reject') {
      final note = await _askNote();
      if (note != null) await _review(s, false, note);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<String>(
            segments: [
              for (final e in _filters.entries)
                ButtonSegment(value: e.key, label: Text(e.value)),
            ],
            selected: {_filter},
            onSelectionChanged: (s) {
              _filter = s.first;
              _reload();
            },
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
              final list = snap.data!;
              if (list.isEmpty)
                return const Center(child: Text('Tidak ada data'));
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _future;
                },
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    final owner = s['profiles'] as Map<String, dynamic>?;
                    return GestureDetector(
                      onTap: () => _detail(s),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s['name'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.green,
                                    ),
                                  ),
                                  Text(
                                    '${owner?['full_name'] ?? '-'}  •  ${s['product_type'] ?? '-'}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  Text(
                                    s['applied_at'] == null
                                        ? ''
                                        : 'Diajukan ${tgl(s['applied_at'])}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: AppColors.muted,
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
