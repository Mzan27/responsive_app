import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_image.dart';

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final _couponCtrl = TextEditingController();
  bool _applyingCoupon = false;

  @override
  void dispose() {
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyCoupon(double subtotal) async {
    final code = _couponCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() => _applyingCoupon = true);
    try {
      final coupon =
          await ref.read(apiServiceProvider).validateCoupon(code, subtotal);
      ref.read(cartProvider.notifier).applyCoupon(coupon);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${coupon.code}: ${coupon.description}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _applyingCoupon = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final cart = ref.watch(cartProvider);
    final remainingForFreeShip =
        (AppConfig.freeShippingThreshold - cart.subtotal).clamp(0.0, 50.0);
    final freeShipProgress =
        (cart.subtotal / AppConfig.freeShippingThreshold).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.t('កន្ត្រកទំនិញ (${cart.totalItemsCount})',
              'Shopping Cart (${cart.totalItemsCount})'),
        ),
        actions: [
          if (cart.items.isNotEmpty)
            IconButton(
              tooltip: s.t('សម្អាតកន្ត្រក', 'Clear Cart'),
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => ref.read(cartProvider.notifier).clear(),
            ),
        ],
      ),
      body: cart.items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.shopping_cart_outlined,
                        size: 72, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text(
                      s.t('កន្ត្រកទំនិញរបស់អ្នកនៅទទេ', 'Your cart is empty'),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.t('សូមជ្រើសរើសស្បែកជើងដែលអ្នកពេញចិត្តជាមុនសិន!',
                          'Explore our latest footwear collection!'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => context.go('/shop'),
                      child: Text(s.t('ទៅកាន់ហាង', 'Browse Shoes')),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: [
                // Free Shipping Progress Bar
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: AppColors.green.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            remainingForFreeShip == 0
                                ? Icons.celebration_rounded
                                : Icons.local_shipping_outlined,
                            size: 16,
                            color: AppColors.green,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              remainingForFreeShip == 0
                                  ? s.t('អ្នកទទួលបានការដឹកជញ្ជូនឥតគិតថ្លៃ!',
                                      'You unlocked FREE delivery!')
                                  : s.t(
                                      'ទិញបន្ថែម \$${remainingForFreeShip.toStringAsFixed(2)} ដើម្បីដឹកជញ្ជូនឥតគិតថ្លៃ',
                                      'Add \$${remainingForFreeShip.toStringAsFixed(2)} more for FREE shipping',
                                    ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.green,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: freeShipProgress,
                          minHeight: 6,
                          backgroundColor: Colors.grey.withValues(alpha: 0.2),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.green),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Cart Items
                ...cart.items.map(
                  (item) => Dismissible(
                    key: ValueKey(item.cartItemId),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.only(right: 20),
                      alignment: Alignment.centerRight,
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.delete_outline,
                          color: Colors.white),
                    ),
                    onDismissed: (_) =>
                        ref.read(cartProvider.notifier).removeItem(item.cartItemId),
                    child: Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: AppProductImage(imagePath: item.image),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.isKm ? item.khmerName : item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${item.brand} • ${item.color}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      // Inline EU Size Dropdown
                                      DropdownButton<int>(
                                        value: item.availableSizes
                                                .contains(item.size)
                                            ? item.size
                                            : item.availableSizes.first,
                                        isDense: true,
                                        underline: const SizedBox.shrink(),
                                        items: item.availableSizes
                                            .map(
                                              (eu) => DropdownMenuItem(
                                                value: eu,
                                                child: Text('EU $eu',
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700)),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (newSize) {
                                          if (newSize != null) {
                                            ref
                                                .read(cartProvider.notifier)
                                                .updateSize(
                                                    item.cartItemId, newSize);
                                          }
                                        },
                                      ),
                                      const Spacer(),
                                      Text(
                                        '\$${(item.price * item.quantity).toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      _QtyBtn(
                                        icon: Icons.remove,
                                        onTap: () => ref
                                            .read(cartProvider.notifier)
                                            .updateQuantity(item.cartItemId,
                                                item.quantity - 1),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12),
                                        child: Text(
                                          '${item.quantity}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                      _QtyBtn(
                                        icon: Icons.add,
                                        onTap: () => ref
                                            .read(cartProvider.notifier)
                                            .updateQuantity(item.cartItemId,
                                                item.quantity + 1),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Coupon Input
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _couponCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          hintText: s.t('កូដបញ្ចុះតម្លៃ (STEPUP10, WELCOME20)',
                              'Promo code (STEPUP10, WELCOME20)'),
                          prefixIcon:
                              const Icon(Icons.confirmation_number_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _applyingCoupon
                          ? null
                          : () => _applyCoupon(cart.subtotal),
                      child: _applyingCoupon
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text(s.t('ប្រើកូដ', 'Apply')),
                    ),
                  ],
                ),
                if (cart.coupon != null) ...[
                  const SizedBox(height: 8),
                  Chip(
                    label: Text(
                        '${cart.coupon!.code} (${cart.coupon!.description})'),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () =>
                        ref.read(cartProvider.notifier).removeCoupon(),
                  ),
                ],
                const SizedBox(height: 18),

                // Price Summary
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _SummaryRow(
                          label: s.t('តម្លៃទំនិញសរុប', 'Subtotal'),
                          value: '\$${cart.subtotal.toStringAsFixed(2)}',
                        ),
                        if (cart.discountAmount > 0)
                          _SummaryRow(
                            label: s.t('បញ្ចុះតម្លៃ', 'Discount'),
                            value:
                                '-\$${cart.discountAmount.toStringAsFixed(2)}',
                            valueColor: AppColors.green,
                          ),
                        _SummaryRow(
                          label: s.t('សេវាដឹកជញ្ជូន (ភ្នំពេញ)',
                              'Shipping (Phnom Penh)'),
                          value: cart.shippingFeeFor() == 0
                              ? s.t('ឥតគិតថ្លៃ', 'FREE')
                              : '\$${cart.shippingFeeFor().toStringAsFixed(2)}',
                          valueColor: cart.shippingFeeFor() == 0
                              ? AppColors.green
                              : null,
                        ),
                        const Divider(height: 22),
                        _SummaryRow(
                          label: s.t('សរុបត្រូវទូទាត់', 'Grand Total'),
                          value:
                              '\$${cart.grandTotalFor().toStringAsFixed(2)}',
                          isBold: true,
                          valueColor: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: cart.items.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () => context.push('/checkout'),
                    icon: const Icon(Icons.lock_outline_rounded),
                    label: Text(
                      s.t(
                        'បន្តទៅការទូទាត់ • \$${cart.grandTotalFor().toStringAsFixed(2)}',
                        'Proceed to Checkout • \$${cart.grandTotalFor().toStringAsFixed(2)}',
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _QtyBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
              fontSize: isBold ? 16 : 14,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
              fontSize: isBold ? 18 : 14,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
