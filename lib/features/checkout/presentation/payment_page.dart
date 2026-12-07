import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';

class PaymentPage extends StatefulWidget {
  final String orderId;
  const PaymentPage({super.key, required this.orderId});
  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> with WidgetsBindingObserver {
  final _db = Supabase.instance.client;
  Map<String, dynamic>? _o, _method;
  String? _err;
  bool _launched = false, _verifying = false, _busy = false;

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
    // pengguna kembali dari aplikasi e-wallet -> dianggap pembayaran selesai
    if (state == AppLifecycleState.resumed && _launched && !_verifying) {
      _pay();
    }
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
      final pay = o['payments'];
      final code = pay is List
          ? (pay.isEmpty ? null : pay.first['method_code'])
          : pay?['method_code'];
      final m = code == null
          ? null
          : await _db
                .from('payment_methods')
                .select('code,name,url_scheme')
                .eq('code', code)
                .maybeSingle();
      if (!mounted) return;
      setState(() {
        _o = o;
        _method = m;
      });
    } catch (_) {
      if (mounted) setState(() => _err = 'Pesanan tidak ditemukan');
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
      appBar: AppBar(title: const Text('Selesaikan Pembayaran')),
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
    final exp = DateTime.parse(o['expires_at']).toLocal();
    final expired = exp.isBefore(DateTime.now());
    final name = _method?['name'] ?? 'E-Wallet';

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
                    : 'Pesanan ${o['order_number']} berstatus ${o['status']}.',
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: () => context.go('/home'),
                child: const Text('Kembali ke Home'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Text(
                'Total Pembayaran',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 6),
              Text(
                rupiah(o['grand_total']),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: AppColors.orange,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'No. Pesanan ${o['order_number']}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                'Metode: $name',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 6),
              Text(
                'Bayar sebelum ${exp.day}/${exp.month}/${exp.year} ${exp.hour.toString().padLeft(2, '0')}:${exp.minute.toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _openWallet,
          child: Text('Bayar dengan $name'),
        ),
        const SizedBox(height: 4),
        Text(
          'Aplikasi $name akan terbuka. Setelah selesai, tutup atau kembali ke Simpul Medan dan pembayaran otomatis dikonfirmasi.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        const SizedBox(height: 16),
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
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: const Text(
            'Batalkan pesanan',
            style: TextStyle(color: AppColors.orange),
          ),
        ),
        TextButton(
          onPressed: () => context.go('/home'),
          child: const Text('Bayar nanti'),
        ),
      ],
    );
  }
}
