import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/cart/logic/cart_provider.dart';
import '../theme/app_theme.dart';
import '../utils/helpers.dart';

class Countdown extends StatefulWidget {
  final String expiresAt;
  final VoidCallback? onExpired;
  final String prefix;
  final bool big;
  const Countdown({
    super.key,
    required this.expiresAt,
    this.onExpired,
    this.prefix = 'Bayar dalam ',
    this.big = false,
  });
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _t;
  late Duration _left;
  bool _fired = false;

  Duration _calc() =>
      DateTime.parse(widget.expiresAt).difference(DateTime.now());

  @override
  void initState() {
    super.initState();
    _left = _calc();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      final l = _calc();
      if (!mounted) return;
      setState(() => _left = l);
      if (l.isNegative && !_fired) {
        _fired = true;
        widget.onExpired?.call();
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_left.isNegative) {
      return const Text(
        'Waktu pembayaran habis',
        style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
      );
    }
    String two(int n) => n.toString().padLeft(2, '0');
    final t =
        '${two(_left.inHours)}:${two(_left.inMinutes % 60)}:${two(_left.inSeconds % 60)}';
    return Text(
      '${widget.prefix}$t',
      style: TextStyle(
        fontSize: widget.big ? 18 : 12,
        fontWeight: FontWeight.w800,
        color: AppColors.orange,
      ),
    );
  }
}

class OrderTimeline extends StatelessWidget {
  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> storeOrders, hampers;
  const OrderTimeline({
    super.key,
    required this.order,
    required this.storeOrders,
    required this.hampers,
  });

  @override
  Widget build(BuildContext context) {
    final st = order['status'] as String;
    if (st == 'dibatalkan' || st == 'kedaluwarsa') {
      return Row(
        children: [
          const Icon(Icons.cancel_outlined, color: Colors.red),
          const SizedBox(width: 8),
          Text(
            st == 'dibatalkan'
                ? 'Pesanan dibatalkan'
                : 'Pesanan kedaluwarsa (tidak dibayar)',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Colors.red,
            ),
          ),
        ],
      );
    }
    final paid = order['paid_at'] != null;
    final directPrepared = storeOrders.any(
      (s) => s['mode'] == 'direct' && s['status'] != 'menunggu',
    );
    final hamperReady = hampers.any(
      (h) =>
          h['status'] == 'produk_lengkap' ||
          h['status'] == 'dikemas' ||
          h['status'] == 'dikirim' ||
          h['status'] == 'diterima',
    );
    final prepared = directPrepared || hamperReady;
    final shipped =
        storeOrders.any(
          (s) =>
              s['mode'] == 'direct' &&
              (s['status'] == 'dikirim' || s['status'] == 'selesai'),
        ) ||
        hampers.any(
          (h) => h['status'] == 'dikirim' || h['status'] == 'diterima',
        );
    final done = st == 'selesai';

    final steps = <(String, bool, String?)>[
      ('Pesanan dibuat', true, tgl(order['created_at'])),
      ('Pembayaran berhasil', paid, paid ? tgl(order['paid_at']) : null),
      ('Pesanan disiapkan', prepared, null),
      ('Pesanan dikirim', shipped, null),
      ('Pesanan diterima', done, null),
    ];
    final current = steps.indexWhere((s) => !s.$2);

    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Icon(
                    steps[i].$2
                        ? Icons.check_circle
                        : (i == current
                              ? Icons.radio_button_checked
                              : Icons.circle_outlined),
                    size: 22,
                    color: steps[i].$2
                        ? AppColors.green
                        : (i == current ? AppColors.orange : AppColors.muted),
                  ),
                  if (i < steps.length - 1)
                    Container(
                      width: 2,
                      height: 26,
                      color: steps[i].$2
                          ? AppColors.green
                          : const Color(0xFFE0DACF),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      steps[i].$1,
                      style: TextStyle(
                        fontWeight: (steps[i].$2 || i == current)
                            ? FontWeight.w800
                            : FontWeight.w400,
                        color: (steps[i].$2 || i == current)
                            ? AppColors.green
                            : AppColors.muted,
                      ),
                    ),
                    if (steps[i].$3 != null)
                      Text(
                        steps[i].$3!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class BuyAgainButton extends StatefulWidget {
  final String orderId;
  const BuyAgainButton({super.key, required this.orderId});
  @override
  State<BuyAgainButton> createState() => _BuyAgainButtonState();
}

class _BuyAgainButtonState extends State<BuyAgainButton> {
  bool _busy = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    final cart = context.read<CartProvider>();
    try {
      final n = await Supabase.instance.client.rpc(
        'reorder_items',
        params: {'p_order_id': widget.orderId},
      );
      await cart.refresh();
      if (!mounted) return;
      if (n == 0) {
        showMsg(context, 'Semua produk pada pesanan ini sedang tidak tersedia');
      } else {
        showMsg(context, '$n produk dimasukkan ke keranjang');
        context.push('/cart');
      }
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(110, 38),
      foregroundColor: AppColors.green,
      side: const BorderSide(color: AppColors.green),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: _busy ? null : _go,
    child: const Text('Beli Lagi'),
  );
}

class ReviewButton extends StatelessWidget {
  final String orderId;
  final VoidCallback? onDone;
  const ReviewButton({super.key, required this.orderId, this.onDone});

  @override
  Widget build(BuildContext context) => ElevatedButton.icon(
    style: ElevatedButton.styleFrom(
      minimumSize: const Size(130, 38),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: () async {
      final r = await context.push<bool>('/orders/$orderId/review');
      if (r == true) onDone?.call();
    },
    icon: const Icon(Icons.star_outline, size: 18),
    label: const Text('Beri Penilaian'),
  );
}
