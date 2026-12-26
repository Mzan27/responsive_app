import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final order = ref.watch(lastOrderProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('ការបញ្ជាទិញជោគជ័យ', 'Order Confirmed')),
      ),
      body: order == null
          ? Center(
              child: ElevatedButton(
                onPressed: () => context.go('/'),
                child: Text(s.t('ត្រឡប់ទៅទំព័រដើម', 'Back to Home')),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 12),
                const Center(
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: AppColors.green,
                    child: Icon(Icons.check_rounded,
                        size: 46, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  s.t('អរគុណសម្រាប់ការបញ្ជាទិញ!', 'Thank You for Your Order!'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Center(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: order.id));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(s.t('បានចម្លងលេខកូដ ${order.id}',
                              'Copied ${order.id}')),
                        ),
                      );
                    },
                    child: Chip(
                      avatar: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(
                        '#${order.id}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (order.telegramNotified
                            ? AppColors.secondary
                            : AppColors.gold)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (order.telegramNotified
                              ? AppColors.secondary
                              : AppColors.gold)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        order.telegramNotified
                            ? Icons.send_rounded
                            : Icons.info_outline_rounded,
                        color: order.telegramNotified
                            ? AppColors.secondary
                            : AppColors.gold,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          order.telegramNotified
                              ? s.t(
                                  'Telegram Notification Dispatched — បានផ្ញើដំណឹងទៅម្ចាស់ហាងរួចរាល់!',
                                  'Telegram Notification Dispatched to store owner!',
                                )
                              : s.t(
                                  'បានរក្សាទុកការបញ្ជាទិញ (សូមពិនិត្យ Bot Token/Chat ID ក្នុងផ្ទាំង Admin → Telegram)',
                                  'Order saved (configure Telegram Bot Token & Chat ID in Admin → Telegram)',
                                ),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('វិក្កយបត្រសង្ខេប', 'Receipt Summary'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        const Divider(height: 20),
                        _Row(s.t('អតិថិជន', 'Customer'), order.customerName),
                        _Row(s.t('ទូរស័ព្ទ', 'Phone'), order.customerPhone),
                        _Row(s.t('វិធីទូទាត់', 'Payment'),
                            '${order.paymentMethod} (${order.paymentStatus})'),
                        _Row(s.t('ស្ថានភាព', 'Status'), order.orderStatus),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              s.t('សរុប', 'Total'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16),
                            ),
                            Text(
                              '\$${order.totalAmount.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => context.push('/tracking?q=${order.id}'),
                  icon: const Icon(Icons.local_shipping_outlined),
                  label: Text(s.t('តាមដានការដឹកជញ្ជូន', 'Track This Order')),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => context.go('/'),
                  child: Text(s.t('បន្តការទិញទំនិញ', 'Continue Shopping')),
                ),
              ],
            ),
    );
  }
}

class _Row extends StatelessWidget {
  final String k;
  final String v;
  const _Row(this.k, this.v);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: const TextStyle(color: Colors.grey)),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
