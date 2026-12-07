import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../logic/cart_provider.dart';

class VoucherPage extends StatefulWidget {
  const VoucherPage({super.key});
  @override
  State<VoucherPage> createState() => _VoucherPageState();
}

class _VoucherPageState extends State<VoucherPage> {
  final _db = Supabase.instance.client;
  final _code = TextEditingController();
  late final Future<List<Map<String, dynamic>>> _future = _load();
  String _filter = 'semua';
  bool _busy = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final d = await _db.from('vouchers').select().order('valid_until');
    return List<Map<String, dynamic>>.from(d);
  }

  Future<void> _apply(String code, String title, String? type) async {
    setState(() => _busy = true);
    final cart = context.read<CartProvider>();
    try {
      // voucher hampers divalidasi saat checkout (tahap 7b)
      if (type != 'hampers') {
        await _db.rpc('preview_checkout', params: {'p_code': code});
      }
      cart.setVoucher(code, title);
      if (!mounted) return;
      showMsg(context, 'Voucher $code dipilih');
      context.pop();
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } catch (_) {
      if (mounted) showMsg(context, 'Tidak dapat terhubung. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _desc(Map<String, dynamic> v) {
    final min = v['min_purchase'] as int;
    final items = v['min_items_same_store'];
    final parts = <String>[];
    if (v['discount_type'] == 'percent')
      parts.add('Diskon ${v['discount_value']}%');
    if (v['discount_type'] == 'fixed')
      parts.add('Diskon ${rupiah(v['discount_value'])}');
    if (v['discount_type'] == 'free_shipping') parts.add('Gratis ongkos kirim');
    if (min > 0) parts.add('Min. pembelian ${rupiah(min)}');
    if (items != null) parts.add('Min. $items produk dari 1 toko');
    return parts.join(' • ');
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = context.watch<CartProvider>().voucherCode;
    return Scaffold(
      appBar: AppBar(title: const Text('Voucher & Promo')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Gagal memuat voucher\n${snap.error}'));
          }
          final all = snap.data!;
          final list = _filter == 'semua'
              ? all
              : all.where((v) => v['voucher_type'] == _filter).toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _code,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        hintText: 'Masukkan kode voucher',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 100,
                    child: ElevatedButton(
                      onPressed: _busy
                          ? null
                          : () {
                              final c = _code.text.trim().toUpperCase();
                              if (c.isEmpty) {
                                showMsg(context, 'Masukkan kode voucher');
                                return;
                              }
                              final found = all
                                  .where(
                                    (v) =>
                                        (v['code'] as String).toUpperCase() ==
                                        c,
                                  )
                                  .firstOrNull;
                              _apply(
                                c,
                                found?['title'] ?? c,
                                found?['voucher_type'],
                              );
                            },
                      child: const Text('Gunakan'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final f in const {
                      'semua': 'Semua',
                      'produk': 'Produk',
                      'hampers': 'Hampers',
                      'ongkir': 'Ongkir',
                    }.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f.value),
                          selected: _filter == f.key,
                          selectedColor: AppColors.green,
                          labelStyle: TextStyle(
                            color: _filter == f.key
                                ? Colors.white
                                : AppColors.green,
                          ),
                          onSelected: (_) => setState(() => _filter = f.key),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('Belum ada voucher tersedia')),
                ),
              for (final v in list)
                GestureDetector(
                  onTap: _busy
                      ? null
                      : () => _apply(v['code'], v['title'], v['voucher_type']),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected == v['code']
                            ? AppColors.green
                            : const Color(0xFFE0DACF),
                        width: selected == v['code'] ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: v['voucher_type'] == 'ongkir'
                                ? const Color(0xFF14785A)
                                : AppColors.orange,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            v['voucher_type'] == 'ongkir'
                                ? Icons.local_shipping
                                : Icons.percent,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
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
                                v['title'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _desc(v),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                              Text(
                                'Berlaku hingga ${tgl(v['valid_until'])}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selected == v['code'])
                          const Icon(
                            Icons.check_circle,
                            color: AppColors.green,
                          ),
                      ],
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0EBDD),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Voucher gratis ongkir diterapkan pada biaya pengiriman saat checkout. Voucher hampers divalidasi saat checkout.',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
