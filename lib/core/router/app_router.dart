import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/dashboard_page.dart';
import '../../features/auth/logic/auth_provider.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/partner_register_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/cart/presentation/cart_page.dart';
import '../../features/cart/presentation/voucher_page.dart';
import '../../features/catalog/presentation/catalog_page.dart';
import '../../features/catalog/presentation/home_page.dart';
import '../../features/catalog/presentation/product_detail_page.dart';
import '../../features/catalog/presentation/product_reviews_page.dart';
import '../../features/catalog/presentation/store_detail_page.dart';
import '../../features/checkout/presentation/checkout_page.dart';
import '../../features/checkout/presentation/order_success_page.dart';
import '../../features/checkout/presentation/payment_page.dart';
import '../../features/hampers/presentation/hampers_page.dart';
import '../../features/notifications/presentation/notifications_page.dart';
import '../../features/orders/presentation/order_detail_page.dart';
import '../../features/orders/presentation/orders_page.dart';
import '../../features/profile/presentation/address_form_page.dart';
import '../../features/profile/presentation/address_page.dart';
import '../../features/profile/presentation/profile_page.dart';

import 'package:provider/provider.dart';

import '../../features/notifications/logic/notif_provider.dart';

import '../../features/orders/presentation/review_page.dart';

const _tabs = ['/home', '/catalog', '/hampers', '/notifications', '/profile'];

GoRouter buildRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (auth.loading) return loc == '/splash' ? null : '/splash';

      final onAuthPage =
          loc == '/login' || loc == '/register' || loc == '/register-partner';
      if (auth.user == null || auth.role == null) {
        return onAuthPage ? null : '/login';
      }
      final home = auth.isStaff ? '/dashboard' : '/home';
      if (onAuthPage || loc == '/splash' || loc == '/') return home;
      if (auth.isStaff && !loc.startsWith('/dashboard')) return '/dashboard';
      if (!auth.isStaff && loc.startsWith('/dashboard')) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (c, s) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/login', builder: (c, s) => const LoginPage()),
      GoRoute(path: '/register', builder: (c, s) => const RegisterPage()),
      GoRoute(
        path: '/register-partner',
        builder: (c, s) => const PartnerRegisterPage(),
      ),
      GoRoute(path: '/dashboard', builder: (c, s) => const DashboardPage()),
      GoRoute(path: '/cart', builder: (c, s) => const CartPage()),
      GoRoute(path: '/vouchers', builder: (c, s) => const VoucherPage()),
      GoRoute(
        path: '/product/:id',
        builder: (c, s) => ProductDetailPage(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/product/:id/reviews',
        builder: (c, s) => ProductReviewsPage(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/store/:id',
        builder: (c, s) => StoreDetailPage(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/addresses',
        builder: (c, s) =>
            AddressPage(selectMode: s.uri.queryParameters['select'] == '1'),
      ),
      GoRoute(
        path: '/addresses/form',
        builder: (c, s) => const AddressFormPage(),
      ),
      GoRoute(
        path: '/checkout',
        builder: (c, s) =>
            CheckoutPage(mode: s.uri.queryParameters['mode'] ?? 'direct'),
      ),
      GoRoute(
        path: '/payment/:id',
        builder: (c, s) => PaymentPage(orderId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/order-success/:id',
        builder: (c, s) => OrderSuccessPage(orderId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/orders', builder: (c, s) => const OrdersPage()),
      GoRoute(
        path: '/orders/:id',
        builder: (c, s) => OrderDetailPage(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/orders/:id/review',
        builder: (c, s) => ReviewPage(orderId: s.pathParameters['id']!),
      ),
      ShellRoute(
        builder: (c, s, child) =>
            _MainShell(location: s.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/home', builder: (c, s) => const HomePage()),
          GoRoute(path: '/catalog', builder: (c, s) => const CatalogPage()),
          GoRoute(
            path: '/hampers',
            builder: (c, s) =>
                HampersPage(fresh: s.uri.queryParameters['from'] == null),
          ),
          GoRoute(
            path: '/notifications',
            builder: (c, s) => const NotificationsPage(),
          ),
          GoRoute(path: '/profile', builder: (c, s) => const ProfilePage()),
        ],
      ),
    ],
  );
}

class _MainShell extends StatelessWidget {
  final String location;
  final Widget child;
  const _MainShell({required this.location, required this.child});

  Widget _tab(
    BuildContext c,
    int i,
    IconData icon,
    IconData sel,
    String label,
    int cur, {
    int badge = 0,
  }) {
    final on = i == cur;
    final color = on ? const Color(0xFF1A4331) : const Color(0xFF8A8F8C);
    return Expanded(
      child: InkWell(
        onTap: () => c.go(_tabs[i]),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: badge > 0,
              label: Text(badge > 99 ? '99+' : '$badge'),
              child: Icon(on ? sel : icon, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: on ? FontWeight.w800 : FontWeight.w400,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotifProvider>().unread;
    final cur = _tabs.indexOf(location).clamp(0, _tabs.length - 1);
    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Color(0x1A000000),
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  children: [
                    _tab(
                      context,
                      0,
                      Icons.home_outlined,
                      Icons.home,
                      'Home',
                      cur,
                    ),
                    _tab(
                      context,
                      1,
                      Icons.menu_book_outlined,
                      Icons.menu_book,
                      'Katalog',
                      cur,
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: () => context.go('/hampers'),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Hampers',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: cur == 2
                                    ? FontWeight.w800
                                    : FontWeight.w400,
                                color: cur == 2
                                    ? const Color(0xFF1A4331)
                                    : const Color(0xFF8A8F8C),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _tab(
                      context,
                      3,
                      Icons.notifications_outlined,
                      Icons.notifications,
                      'Notifikasi',
                      cur,
                      badge: unread,
                    ),
                    _tab(
                      context,
                      4,
                      Icons.person_outline,
                      Icons.person,
                      'Profil',
                      cur,
                    ),
                  ],
                ),
                Positioned(
                  top: -22,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: () => context.go('/hampers'),
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: cur == 2
                              ? const Color(0xFF1A4331)
                              : const Color(0xFF6A9A82),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.card_giftcard,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
