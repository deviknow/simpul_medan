import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/logic/auth_provider.dart';
import '../logic/notif_provider.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool _onlyOrders = false;

  String _ago(String iso) {
    final d = DateTime.now().difference(DateTime.parse(iso).toLocal());
    if (d.inMinutes < 1) return 'Baru saja';
    if (d.inMinutes < 60) return '${d.inMinutes} menit lalu';
    if (d.inHours < 24) return '${d.inHours} jam lalu';
    return '${d.inDays} hari lalu';
  }

  IconData _icon(String t) => switch (t) {
    'shipping' => Icons.local_shipping_outlined,
    'payment' => Icons.payments_outlined,
    'promo' => Icons.card_giftcard,
    _ => Icons.receipt_long_outlined,
  };

  Future<void> _open(Map<String, dynamic> n) async {
    final np = context.read<NotifProvider>();
    final staff = context.read<AuthProvider>().isStaff;
    await np.markRead(n);
    if (!staff && n['ref_order_id'] != null && mounted) {
      context.push('/orders/${n['ref_order_id']}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final np = context.watch<NotifProvider>();
    final list = np.items
        .where((n) => !_onlyOrders || n['type'] != 'promo')
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (np.unread > 0)
            TextButton(
              onPressed: np.markAllRead,
              child: const Text('Tandai dibaca'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Semua')),
                ButtonSegment(value: true, label: Text('Pesanan')),
              ],
              selected: {_onlyOrders},
              onSelectionChanged: (s) => setState(() => _onlyOrders = s.first),
            ),
          ),
          Expanded(
            child: np.loading
                ? const Center(child: CircularProgressIndicator())
                : np.error != null && np.items.isEmpty
                ? Center(child: Text('Gagal memuat notifikasi\n${np.error}'))
                : RefreshIndicator(
                    onRefresh: np.refresh,
                    child: list.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(child: Text('Belum ada notifikasi')),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: list.length,
                            itemBuilder: (_, i) {
                              final n = list[i];
                              final unread =
                                  n['is_read'] == false && n['user_id'] != null;
                              return GestureDetector(
                                onTap: () => _open(n),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: unread
                                        ? AppColors.soft
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: AppColors.peach,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Icon(
                                          _icon(n['type']),
                                          color: AppColors.orange,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              n['title'],
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.green,
                                              ),
                                            ),
                                            if (n['body'] != null)
                                              Text(
                                                n['body'],
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: AppColors.muted,
                                                ),
                                              ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _ago(n['created_at']),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (unread)
                                        Container(
                                          width: 10,
                                          height: 10,
                                          decoration: const BoxDecoration(
                                            color: AppColors.orange,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
