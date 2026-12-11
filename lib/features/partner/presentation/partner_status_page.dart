import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/logic/auth_provider.dart';
import 'partner_resubmit_page.dart';

class PartnerStatusPage extends StatefulWidget {
  final Map<String, dynamic>? store;
  final Future<void> Function() onRefresh;
  const PartnerStatusPage({
    super.key,
    required this.store,
    required this.onRefresh,
  });
  @override
  State<PartnerStatusPage> createState() => _PartnerStatusPageState();
}

class _PartnerStatusPageState extends State<PartnerStatusPage> {
  bool _busy = false;

  Future<void> _check() async {
    setState(() => _busy = true);
    await widget.onRefresh();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final st = s?['status'] as String?;
    final note = s?['review_note'] as String?;

    IconData icon = Icons.hourglass_top;
    Color color = AppColors.orange;
    String title = 'Pengajuan sedang ditinjau';
    String body =
        'Admin sedang memeriksa data tokomu. Kamu akan mendapat notifikasi setelah ada keputusan. Tekan "Cek status" untuk memperbarui.';
    if (s == null) {
      title = 'Akunmu belum terhubung ke toko';
      body = 'Hubungi Admin untuk bantuan.';
    } else if (st == 'rejected') {
      icon = Icons.cancel_outlined;
      color = Colors.red;
      title = 'Pengajuan ditolak';
      body = 'Alasan: ${note ?? '-'}';
    } else if (st == 'suspended') {
      icon = Icons.block;
      color = Colors.red;
      title = 'Toko dinonaktifkan';
      body = 'Tokomu dinonaktifkan oleh Admin. Hubungi Admin untuk informasi lebih lanjut.';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Status Pengajuan Mitra')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 72, color: color),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
                if (s != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Toko: ${s['name']}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                if (st == 'rejected' && s != null) ...[
                  ElevatedButton(
                    onPressed: () async {
                      final ok = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => PartnerResubmitPage(store: s),
                        ),
                      );
                      if (ok == true) _check();
                    },
                    child: const Text('Perbaiki & Ajukan Ulang'),
                  ),
                  const SizedBox(height: 8),
                ],
                ElevatedButton(
                  onPressed: _busy ? null : _check,
                  child: const Text('Cek status'),
                ),
                TextButton(
                  onPressed: context.read<AuthProvider>().signOut,
                  child: const Text('Keluar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
