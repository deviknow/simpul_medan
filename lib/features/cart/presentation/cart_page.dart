import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../logic/cart_provider.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Keranjang')),
      body: cart.items.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.shopping_bag_outlined,
                    size: 64,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: 8),
                  const Text('Keranjangmu masih kosong'),
                  TextButton(
                    onPressed: () => context.go('/catalog'),
                    child: const Text('Mulai belanja'),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      Checkbox(
                        value: cart.allSelected,
                        activeColor: AppColors.green,
                        onChanged: (v) => cart.setAll(v ?? false),
                      ),
                      const Text(
                        'Pilih Semua',
                        style: TextStyle(color: AppColors.green),
                      ),
                      const Spacer(),
                      Text(
                        '${cart.count} Produk',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: cart.items.length,
                    itemBuilder: (_, i) => _Tile(item: cart.items[i]),
                  ),
                ),
                _Bottom(cart: cart),
              ],
            ),
    );
  }
}

class _Tile extends StatelessWidget {
  final CartItem item;
  const _Tile({required this.item});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Checkbox(
            value: item.selected,
            activeColor: AppColors.green,
            onChanged: (v) => cart.setSelected(item, v ?? false),
          ),
          GestureDetector(
            onTap: () => context.push('/product/${item.productId}'),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 72,
                height: 72,
                child: item.imageUrl == null
                    ? Container(
                        color: AppColors.soft,
                        child: const Icon(
                          Icons.bakery_dining,
                          color: AppColors.green,
                        ),
                      )
                    : Image.network(
                        item.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Container(color: AppColors.soft),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
                Text(
                  item.storeName,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
                Text(
                  rupiah(item.price),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.orange,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _Step(
                      icon: Icons.remove,
                      onTap: item.quantity > 1
                          ? () => cart.setQty(item, item.quantity - 1)
                          : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '${item.quantity}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    _Step(
                      icon: Icons.add,
                      onTap: () {
                        if (item.quantity + 1 > item.stock) {
                          showMsg(context, 'Stok hanya tersisa ${item.stock}');
                        } else {
                          cart.setQty(item, item.quantity + 1);
                        }
                      },
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.orange,
                      ),
                      onPressed: () {
                        cart.remove(item);
                        showMsg(context, '${item.name} dihapus dari keranjang');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _Step({required this.icon, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: onTap == null ? const Color(0xFFEFEFEF) : AppColors.green,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        icon,
        size: 16,
        color: onTap == null ? AppColors.muted : Colors.white,
      ),
    ),
  );
}

class _Bottom extends StatelessWidget {
  final CartProvider cart;
  const _Bottom({required this.cart});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/vouchers'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.confirmation_number_outlined,
                      color: AppColors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cart.voucherCode == null
                            ? 'Voucher & Promo'
                            : 'Voucher: ${cart.voucherCode}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.green,
                        ),
                      ),
                    ),
                    if (cart.voucherCode != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: cart.clearVoucher,
                      )
                    else
                      const Text(
                        'Pilih',
                        style: TextStyle(color: AppColors.orange),
                      ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
              ),
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Subtotal produk dipilih',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.green,
                        ),
                      ),
                      Text(
                        '${cart.selectedCount} dari ${cart.count} produk',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  rupiah(cart.selectedSubtotal),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: AppColors.green,
                      side: const BorderSide(color: AppColors.green),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => cart.selectedCount == 0
                        ? showMsg(context, 'Pilih minimal satu produk')
                        : context.push('/checkout?mode=direct'),
                    child: const Text('Checkout'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => cart.selectedCount == 0
                        ? showMsg(context, 'Pilih minimal satu produk')
                        : _toHamper(context),
                    child: const Text('Atur Hampers →'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _toHamper(BuildContext context) async {
  final cart = context.read<CartProvider>();
  try {
    await Supabase.instance.client.rpc('cart_to_hamper');
    await cart.refresh();
    if (context.mounted) context.go('/hampers?from=cart');
  } on PostgrestException catch (e) {
    if (context.mounted) showMsg(context, e.message);
  }
}
