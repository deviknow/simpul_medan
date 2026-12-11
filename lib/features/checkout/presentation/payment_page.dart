import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../../core/widgets/order_widgets.dart';

class PaymentPage extends StatefulWidget {
  final String orderId;
  const PaymentPage({super.key, required this.orderId});
  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> with WidgetsBindingObserver {
  final _db = Supabase.instance.client;
  Map<String, dynamic>? _o;
  List<Map<String, dynamic>> _methods = [];
  String? _code, _err;
  bool _launched = false, _verifying = false, _busy = false;

  Map<String, dynamic>? get _method =>
      _methods.where((m) => m['code'] == _code).firstOrNull;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // kembali dari aplikasi e-wallet -> pembayaran dianggap selesai
    if (state == AppLifecycleState.resumed && _launched && !_verifying) _pay();
  }

  Future<void> _load() async {
    try {
      final o = await _db
          .from('orders')
          .select(
            'order_number,grand_total,status,expires_at,payments(method_code)',
          )
          .eq('id', widget.orderId)
          .single();
      final m = await _db
          .from('payment_methods')
          .select('code,name,description,url_scheme')
          .eq('is_active', true);
      final pay = o['payments'];
      final code = pay is List
          ? (pay.isEmpty ? null : pay.first['method_code'])
          : pay?['method_code'];
      if (!mounted) return;
      setState(() {
        _o = o;
        _methods = List<Map<String, dynamic>>.from(m);
        _code = code;
      });
    } catch (_) {
      if (mounted) setState(() => _err = 'Pesanan tidak ditemukan');
    }
  }

  Future<void> _select(String code) async {
    final old = _code;
    setState(() => _code = code);
    try {
      await _db.rpc(
        'change_payment_method',
        params: {'p_order_id': widget.orderId, 'p_code': code},
      );
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() => _code = old);
        showMsg(context, e.message);
      }
    }
  }

  Future<void> _openWallet() async {
    final scheme = _method?['url_scheme'] as String?;
    final name = _method?['name'] ?? 'e-wallet';
    if (scheme == null || scheme.isEmpty) {
      showMsg(
        context,
        'Tautan $name belum diatur. Gunakan simulasi pembayaran.',
      );
      return;
    }
    try {
      final ok = await launchUrl(
        Uri.parse(scheme),
        mode: LaunchMode.externalApplication,
      );
      if (ok) {
        _launched = true;
      } else if (mounted) {
        showMsg(
          context,
          'Aplikasi $name tidak ditemukan. Gunakan simulasi pembayaran.',
        );
      }
    } catch (_) {
      if (mounted) {
        showMsg(
          context,
          'Aplikasi $name tidak ditemukan. Gunakan simulasi pembayaran.',
        );
      }
    }
  }

  Future<void> _pay() async {
    setState(() => _verifying = true);
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    try {
      await _db.rpc(
        'pay_order_simulated',
        params: {'p_order_id': widget.orderId},
      );
      _launched = false;
      if (mounted) context.go('/order-success/${widget.orderId}');
    } on PostgrestException catch (e) {
      _launched = false;
      if (mounted) {
        showMsg(context, e.message);
        setState(() => _verifying = false);
      }
    }
  }

  Future<void> _cancel() async {
    setState(() => _busy = true);
    try {
      await _db.rpc('cancel_order', params: {'p_order_id': widget.orderId});
      if (!mounted) return;
      showMsg(context, 'Pesanan dibatalkan');
      context.go('/home');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: _err != null
          ? Center(child: Text(_err!))
          : o == null
          ? const Center(child: CircularProgressIndicator())
          : _verifying
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Memverifikasi pembayaran...'),
                ],
              ),
            )
          : _content(o),
    );
  }

  Widget _content(Map<String, dynamic> o) {
    final pending = o['status'] == 'menunggu_pembayaran';
    final expired = DateTime.parse(o['expires_at']).isBefore(DateTime.now());

    if (!pending || expired) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                expired && pending
                    ? 'Pesanan ${o['order_number']} sudah kedaluwarsa.'
                    : 'Pesanan ${o['order_number']} sudah ${o['status']}.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 46),
                ),
                onPressed: () => context.go('/orders/${widget.orderId}'),
                child: const Text('Lihat Pesanan'),
              ),
            ],
          ),
        ),
      );
    }

    final name = _method?['name'] ?? 'E-Wallet';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Countdown(
                expiresAt: o['expires_at'],
                big: true,
                prefix: 'Selesaikan dalam ',
                onExpired: _load,
              ),
              const SizedBox(height: 14),
              const Text(
                'Total Pembayaran',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 4),
              Text(
                rupiah(o['grand_total']),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: AppColors.orange,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'No. Pesanan ${o['order_number']}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Metode Pembayaran',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.green,
                ),
              ),
              const Divider(height: 18),
              for (final m in _methods)
                InkWell(
                  onTap: () => _select(m['code']),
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
                          _code == m['code']
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          color: _code == m['code']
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
        const SizedBox(height: 18),
        ElevatedButton(
          onPressed: _openWallet,
          child: Text('Bayar dengan $name'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
          child: Text(
            'Aplikasi $name akan terbuka. Setelah selesai, kembali ke Simpul Medan dan pembayaran otomatis dikonfirmasi.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: AppColors.green,
            side: const BorderSide(color: AppColors.green),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _pay,
          child: const Text('Simulasikan pembayaran (tanpa aplikasi)'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: const Text(
            'Batalkan pesanan',
            style: TextStyle(color: AppColors.orange),
          ),
        ),
        TextButton(
          onPressed: () => context.go('/orders'),
          child: const Text('Bayar nanti (lihat di Pesanan Saya)'),
        ),
      ],
    );
  }
}
