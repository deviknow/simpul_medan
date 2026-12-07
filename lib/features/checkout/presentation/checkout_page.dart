import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../cart/logic/cart_provider.dart';

class CheckoutPage extends StatefulWidget {
  final String mode; // 'direct' atau 'hamper'
  const CheckoutPage({super.key, this.mode = 'direct'});
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _db = Supabase.instance.client;
  bool _loading = true, _busy = false;
  String? _loadError, _voucherError, _addrId, _payCode;
  List<Map<String, dynamic>> _addresses = [], _methods = [], _hItems = [];
  Map<String, dynamic>? _hamper, _calc;

  bool get _isHamper => widget.mode == 'hamper';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _fetchAddresses() async {
    final a = await _db
        .from('addresses')
        .select()
        .order('is_default', ascending: false)
        .order('created_at');
    _addresses = List<Map<String, dynamic>>.from(a);
    if (_addresses.every((x) => x['id'] != _addrId)) {
      _addrId = _addresses.isEmpty ? null : _addresses.first['id'];
    }
  }

  Future<void> _recalc() async {
    final code = context.read<CartProvider>().voucherCode;
    try {
      _calc = Map<String, dynamic>.from(
        await _db.rpc(
          'preview_checkout',
          params: {'p_code': code, 'p_mode': widget.mode},
        ),
      );
      _voucherError = null;
    } on PostgrestException catch (e) {
      if (code == null) rethrow;
      _voucherError = e.message;
      _calc = Map<String, dynamic>.from(
        await _db.rpc(
          'preview_checkout',
          params: {'p_code': null, 'p_mode': widget.mode},
        ),
      );
    }
  }

  Future<void> _init() async {
    try {
      await context.read<CartProvider>().refresh();
      await _fetchAddresses();
      final m = await _db
          .from('payment_methods')
          .select('code,name,description')
          .eq('is_active', true);
      final h = await _db
          .from('hampers')
          .select(
            'message,box_types(name,price),hamper_items(quantity,products(name,price,stores(name)))',
          )
          .single();
      _methods = List<Map<String, dynamic>>.from(m);
      _payCode = _methods.isEmpty ? null : _methods.first['code'];
      _hamper = h;
      _hItems = List<Map<String, dynamic>>.from(h['hamper_items'] ?? [])
          .where((i) => i['products'] != null)
          .toList();
      if (!_isHamper) _hItems = [];
      await _recalc();
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _changeAddress() async {
    final id = await context.push<String>('/addresses?select=1');
    try {
      await _fetchAddresses();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      if (id != null) _addrId = id;
    });
  }

  Future<void> _addAddress() async {
    final ok = await context.push<bool>('/addresses/form');
    if (ok == true) {
      await _fetchAddresses();
      if (mounted) setState(() {});
    }
  }

  Future<void> _pickVoucher() async {
    await context.push('/vouchers');
    try {
      await _recalc();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _dropVoucher() async {
    context.read<CartProvider>().clearVoucher();
    try {
      await _recalc();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _order() async {
    if (_addrId == null) {
      showMsg(context, 'Tambahkan alamat pengiriman dulu');
      return;
    }
    if (_payCode == null) {
      showMsg(context, 'Pilih metode pembayaran');
      return;
    }
    setState(() => _busy = true);
    final cart = context.read<CartProvider>();
    try {
      final id = await _db.rpc(
        'place_order',
        params: {
          'p_address_id': _addrId,
          'p_payment_code': _payCode,
          'p_voucher_code': cart.voucherCode,
          'p_mode': widget.mode,
        },
      );
      cart.clearVoucher();
      await cart.refresh();
      if (!mounted) return;
      context.pushReplacement('/payment/$id');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } catch (_) {
      if (mounted) showMsg(context, 'Tidak dapat terhubung. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(String title, IconData icon, Widget child, {Widget? action}) =>
      Container(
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
                Icon(icon, color: AppColors.orange, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.green,
                    ),
                  ),
                ),
                if (action != null) action,
              ],
            ),
            const Divider(height: 20),
            child,
          ],
        ),
      );

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            fontSize: bold ? 17 : 14,
            color: color,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final direct = _isHamper
        ? <CartItem>[]
        : cart.items.where((i) => i.selected).toList();
    final hasHamper = _hItems.isNotEmpty;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pembayaran')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pembayaran')),
        body: Center(child: Text('Gagal memuat checkout\n$_loadError')),
      );
    }
    if (direct.isEmpty && !hasHamper) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pembayaran')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Tidak ada item untuk di-checkout'),
              TextButton(
                onPressed: () => context.go('/catalog'),
                child: const Text('Kembali belanja'),
              ),
            ],
          ),
        ),
      );
    }

    final addr = _addresses.where((a) => a['id'] == _addrId).firstOrNull;
    final c = _calc!;
    final box = _hamper?['box_types'] as Map<String, dynamic>?;
    final msg = _hamper?['message'] as String?;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card(
            'Alamat Pengiriman',
            Icons.location_on_outlined,
            addr == null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(180, 42),
                      ),
                      onPressed: _addAddress,
                      child: const Text('Tambah Alamat'),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${addr['recipient_name']}  •  ${addr['phone']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${addr['street']}${addr['district'] == null ? '' : ', ${addr['district']}'}, ${addr['city']}, ${addr['province']} ${addr['postal_code'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
            action: addr == null
                ? null
                : TextButton(
                    onPressed: _changeAddress,
                    child: const Text('Ubah'),
                  ),
          ),
          if (direct.isNotEmpty)
            _card(
              'Pembelian Biasa · ${direct.length} Produk',
              Icons.shopping_bag_outlined,
              Column(
                children: [
                  for (final i in direct)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  i.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  i.storeName,
                                  style: const TextStyle(
                                    fontSize: 11,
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
                                rupiah(i.price * i.quantity),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.orange,
                                ),
                              ),
                              Text(
                                'x${i.quantity}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              action: TextButton(
                onPressed: () => context.pop(),
                child: const Text('Ubah'),
              ),
            ),
          if (hasHamper)
            _card(
              'Custom Hampers · ${_hItems.length} Produk',
              Icons.card_giftcard,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final i in _hItems)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${i['products']['name']} (${i['products']['stores']?['name'] ?? ''})',
                            ),
                          ),
                          Text('x${i['quantity']}'),
                        ],
                      ),
                    ),
                  const Divider(height: 20),
                  Text(
                    'KEMASAN',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    box == null
                        ? 'Belum dipilih (wajib sebelum membuat pesanan)'
                        : '${box['name']} • ${rupiah(box['price'])}',
                  ),
                  if (msg != null && msg.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'PESAN UCAPAN',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('“$msg”'),
                  ],
                ],
              ),
              action: TextButton(
                onPressed: () => context.pop(),
                child: const Text('Ubah'),
              ),
            ),
          _card(
            'Voucher',
            Icons.confirmation_number_outlined,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        cart.voucherCode ?? 'Belum ada voucher dipilih',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cart.voucherCode == null
                              ? AppColors.muted
                              : AppColors.green,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_voucherError != null)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDECEA),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Voucher tidak dapat dipakai: $_voucherError',
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
              ],
            ),
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cart.voucherCode != null)
                  TextButton(
                    onPressed: _dropVoucher,
                    child: const Text('Lepas'),
                  ),
                TextButton(onPressed: _pickVoucher, child: const Text('Pilih')),
              ],
            ),
          ),
          _card(
            'Pengiriman',
            Icons.local_shipping_outlined,
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Reguler\nEstimasi tiba 2–3 hari',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                Text(
                  '${c['shipments']} pengiriman',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          _card(
            'Metode Pembayaran',
            Icons.account_balance_wallet_outlined,
            Column(
              children: [
                for (final m in _methods)
                  InkWell(
                    onTap: () => setState(() => _payCode = m['code']),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.orange,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              (m['name'] as String).substring(0, 1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m['name'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  m['description'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            _payCode == m['code']
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: _payCode == m['code']
                                ? AppColors.green
                                : AppColors.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          _card(
            'Ringkasan Pesanan',
            Icons.receipt_long_outlined,
            Column(
              children: [
                _row('Subtotal', rupiah(c['subtotal'])),
                if ((c['packaging_fee'] as int) > 0)
                  _row('Biaya Kemasan', rupiah(c['packaging_fee'])),
                _row('Ongkos Kirim', rupiah(c['shipping_total'])),
                if ((c['discount_total'] as int) > 0)
                  _row(
                    'Diskon voucher',
                    '- ${rupiah(c['discount_total'])}',
                    color: AppColors.green,
                  ),
                const Divider(height: 20),
                _row(
                  'Total',
                  rupiah(c['grand_total']),
                  bold: true,
                  color: AppColors.orange,
                ),
              ],
            ),
          ),
          const SizedBox(height: 70),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: ElevatedButton(
            onPressed: (_busy || _voucherError != null) ? null : _order,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _voucherError != null
                        ? 'Lepas voucher dulu'
                        : 'Buat Pesanan • ${rupiah(c['grand_total'])}',
                  ),
          ),
        ),
      ),
    );
  }
}
