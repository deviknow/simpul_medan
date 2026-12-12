import 'package:flutter/material.dart';
import 'live_reload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import 'admin_ui.dart';

class AdminVouchersPage extends StatefulWidget {
  const AdminVouchersPage({super.key});
  @override
  State<AdminVouchersPage> createState() => _AdminVouchersPageState();
}

class _AdminVouchersPageState extends State<AdminVouchersPage> with LiveReload<AdminVouchersPage> {
  @override
  List<String> get liveTables => ['vouchers'];
  @override
  void liveRefresh() => _reload();

  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _f = _load();

  static const _types = {
    'produk': 'Produk',
    'hampers': 'Hampers',
    'ongkir': 'Ongkir',
  };

  Future<List<Map<String, dynamic>>> _load() async =>
      List<Map<String, dynamic>>.from(
        await _db
            .from('vouchers')
            .select()
            .order('created_at', ascending: false),
      );

  void _reload() => setState(() => _f = _load());

  Future<void> _edit([Map<String, dynamic>? v]) async {
    final code = TextEditingController(text: (v?['code'] as String?) ?? '');
    final title = TextEditingController(text: (v?['title'] as String?) ?? '');
    final value = TextEditingController(
      text: (v?['discount_value'] ?? 0) == 0 ? '' : '${v?['discount_value']}',
    );
    final maxD = TextEditingController(
      text: v?['max_discount']?.toString() ?? '',
    );
    final minP = TextEditingController(text: '${v?['min_purchase'] ?? 0}');
    final minItems = TextEditingController(
      text: v?['min_items_same_store']?.toString() ?? '',
    );
    final quota = TextEditingController(text: v?['quota']?.toString() ?? '');
    String type = (v?['voucher_type'] as String?) ?? 'produk';
    String dtype = (v?['discount_type'] as String?) == 'percent'
        ? 'percent'
        : 'fixed';
    bool active = (v?['is_active'] as bool?) ?? true;
    DateTime until = v == null
        ? DateTime.now().add(const Duration(days: 30))
        : DateTime.parse(v['valid_until']).toLocal();

    final ok = await adminForm(
      context,
      title: v == null ? 'Tambah Voucher' : 'Ubah Voucher',
      fields: (setS) => [
        tf(code, 'Kode voucher', enabled: v == null, hint: 'contoh: HEMAT15'),
        tf(title, 'Judul'),
        const Text(
          'Jenis voucher',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final e in _types.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: type == e.key,
                selectedColor: AppColors.green,
                labelStyle: TextStyle(
                  color: type == e.key ? Colors.white : AppColors.green,
                ),
                onSelected: (_) => setS(() => type = e.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (type == 'ongkir')
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Voucher ongkir menggratiskan seluruh ongkos kirim.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          )
        else ...[
          Wrap(
            spacing: 8,
            children: [
              for (final e in {
                'fixed': 'Nominal (Rp)',
                'percent': 'Persen (%)',
              }.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: dtype == e.key,
                  selectedColor: AppColors.green,
                  labelStyle: TextStyle(
                    color: dtype == e.key ? Colors.white : AppColors.green,
                  ),
                  onSelected: (_) => setS(() => dtype = e.key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          tf(
            value,
            dtype == 'percent' ? 'Besar diskon (%)' : 'Besar diskon (Rp)',
            type: TextInputType.number,
          ),
          if (dtype == 'percent')
            tf(
              maxD,
              'Maksimal potongan Rp (opsional)',
              type: TextInputType.number,
            ),
        ],
        tf(minP, 'Minimum pembelian (Rp)', type: TextInputType.number),
        if (type == 'produk')
          tf(
            minItems,
            'Min. jumlah produk dari 1 toko (opsional)',
            type: TextInputType.number,
          ),
        tf(
          quota,
          'Kuota pemakaian (kosong = tanpa batas)',
          type: TextInputType.number,
        ),
        Row(
          children: [
            Expanded(
              child: Text('Berlaku hingga ${tgl(until.toIso8601String())}'),
            ),
            TextButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: until,
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                );
                if (d != null) setS(() => until = d);
              },
              child: const Text('Ubah'),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Aktif'),
          value: active,
          onChanged: (x) => setS(() => active = x),
        ),
      ],
      onSave: () async {
        final c = code.text.trim().toUpperCase().replaceAll(RegExp(r'\s'), '');
        if (v == null && c.length < 3) return 'Kode minimal 3 karakter';
        if (title.text.trim().isEmpty) return 'Judul wajib diisi';
        final dt = type == 'ongkir' ? 'free_shipping' : dtype;
        int val = 0;
        if (dt != 'free_shipping') {
          val = int.tryParse(value.text.trim()) ?? 0;
          if (val <= 0) return 'Besar diskon harus lebih dari 0';
          if (dt == 'percent' && val > 100) return 'Persen maksimal 100';
        }
        final mp = int.tryParse(minP.text.trim());
        if (mp == null || mp < 0)
          return 'Minimum pembelian harus angka 0 atau lebih';
        int? mx;
        if (dt == 'percent' && maxD.text.trim().isNotEmpty) {
          mx = int.tryParse(maxD.text.trim());
          if (mx == null || mx <= 0)
            return 'Maksimal potongan harus angka positif';
        }
        int? mi;
        if (type == 'produk' && minItems.text.trim().isNotEmpty) {
          mi = int.tryParse(minItems.text.trim());
          if (mi == null || mi <= 0)
            return 'Minimal jumlah produk harus angka positif';
        }
        int? qt;
        if (quota.text.trim().isNotEmpty) {
          qt = int.tryParse(quota.text.trim());
          if (qt == null || qt <= 0) return 'Kuota harus angka positif';
        }
        final end = DateTime(until.year, until.month, until.day, 23, 59, 59);
        if (v == null && end.isBefore(DateTime.now())) {
          return 'Tanggal berlaku harus di masa depan';
        }
        final data = {
          'title': title.text.trim(),
          'voucher_type': type,
          'discount_type': dt,
          'discount_value': val,
          'max_discount': mx,
          'min_purchase': mp,
          'min_items_same_store': mi,
          'quota': qt,
          'valid_until': end.toUtc().toIso8601String(),
          'is_active': active,
        };
        if (v == null) {
          await _db.from('vouchers').insert({...data, 'code': c});
        } else {
          await _db.from('vouchers').update(data).eq('id', v['id']);
        }
        return null;
      },
    );
    if (ok) _reload();
  }

  Future<void> _toggle(Map<String, dynamic> v, bool x) async {
    try {
      await _db.from('vouchers').update({'is_active': x}).eq('id', v['id']);
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  String _desc(Map<String, dynamic> v) {
    final p = <String>[];
    switch (v['discount_type']) {
      case 'percent':
        p.add('Diskon ${v['discount_value']}%');
      case 'fixed':
        p.add('Diskon ${rupiah(v['discount_value'])}');
      default:
        p.add('Gratis ongkir');
    }
    if ((v['min_purchase'] as int) > 0)
      p.add('min. ${rupiah(v['min_purchase'])}');
    if (v['min_items_same_store'] != null) {
      p.add('min. ${v['min_items_same_store']} produk/toko');
    }
    return p.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Voucher'),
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
            return const Center(child: Text('Belum ada voucher'));
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final v = list[i];
              final expired = DateTime.parse(v['valid_until'])
                  .isBefore(DateTime.now());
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
                        onTap: () => _edit(v),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v['code'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: AppColors.green,
                              ),
                            ),
                            Text(
                              '${v['title']}  •  ${_types[v['voucher_type']]}',
                            ),
                            Text(
                              _desc(v),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                            Text(
                              'Sampai ${tgl(v['valid_until'])}${expired ? ' (kedaluwarsa)' : ''}  •  Dipakai ${v['used_count']}${v['quota'] == null ? '' : '/${v['quota']}'}',
                              style: TextStyle(
                                fontSize: 11,
                                color: expired ? Colors.red : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: v['is_active'] == true,
                      activeThumbColor: AppColors.green,
                      onChanged: (x) => _toggle(v, x),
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
