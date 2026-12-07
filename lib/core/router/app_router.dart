import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/dashboard_page.dart';
import '../../features/auth/logic/auth_provider.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/cart/presentation/cart_page.dart';
import '../../features/cart/presentation/voucher_page.dart';
import '../../features/catalog/presentation/catalog_page.dart';
import '../../features/catalog/presentation/home_page.dart';
import '../../features/catalog/presentation/product_detail_page.dart';
import '../../features/catalog/presentation/product_reviews_page.dart';
import '../../features/catalog/presentation/store_detail_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../widgets/placeholder_page.dart';
import '../../features/checkout/presentation/checkout_page.dart';
import '../../features/checkout/presentation/order_success_page.dart';
import '../../features/checkout/presentation/payment_page.dart';
import '../../features/hampers/presentation/hampers_page.dart';
import '../../features/profile/presentation/address_form_page.dart';
import '../../features/profile/presentation/address_page.dart';
import '../../features/notifications/presentation/notifications_page.dart';
import '../../features/orders/presentation/order_detail_page.dart';
import '../../features/orders/presentation/orders_page.dart';

const _tabs = ['/home', '/catalog', '/hampers', '/notifications', '/profile'];

GoRouter buildRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (auth.loading) return loc == '/splash' ? null : '/splash';

      final onAuthPage = loc == '/login' || loc == '/register';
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
        path: '/order-success/:id',
        builder: (c, s) => OrderSuccessPage(orderId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/store/:id',
        builder: (c, s) => StoreDetailPage(id: s.pathParameters['id']!),
      ),
      GoRoute(path: '/orders', builder: (c, s) => const OrdersPage()),
      GoRoute(
        path: '/orders/:id',
        builder: (c, s) => OrderDetailPage(id: s.pathParameters['id']!),
      ),
      ShellRoute(
        builder: (c, s, child) =>
            _MainShell(location: s.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/home', builder: (c, s) => const HomePage()),
          GoRoute(path: '/catalog', builder: (c, s) => const CatalogPage()),
          GoRoute(
            path: '/hampers',
            builder: (c, s) => const PlaceholderPage(
              title: 'Custom Hampers',
              note: 'Dibuat di tahap 7b.',
            ),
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

  @override
  Widget build(BuildContext context) {
    final idx = _tabs.indexOf(location).clamp(0, _tabs.length - 1);
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (i) => context.go(_tabs[i]),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Katalog',
          ),
          NavigationDestination(
            icon: Icon(Icons.card_giftcard_outlined),
            selectedIcon: Icon(Icons.card_giftcard),
            label: 'Hampers',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Notifikasi',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
