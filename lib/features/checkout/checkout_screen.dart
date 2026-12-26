import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/data/cambodia_locations.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_image.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  String _province = 'Phnom Penh';
  String _district = 'Tuol Kouk';
  String _paymentMethod = 'KHQR'; // KHQR | COD | BANK
  bool _submitting = false;
  bool _khqrVerified = false;
  String? _khqrTxnId;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider);
    if (user != null) {
      _nameCtrl.text = user.name;
      _emailCtrl.text = user.email;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyKhqr(double total) async {
    setState(() => _submitting = true);
    try {
      final res = await ref.read(apiServiceProvider).verifyKhqr(total);
      setState(() {
        _khqrVerified = res['success'] == true;
        _khqrTxnId = res['transactionId']?.toString();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.green,
            content: Text('KHQR Verified: ${_khqrTxnId ?? 'OK'}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) return;
    final cart = ref.read(cartProvider);
    if (cart.items.isEmpty) return;

    final isPP = _province == 'Phnom Penh';
    final total = cart.grandTotalFor(isPhnomPenh: isPP);

    if (_paymentMethod == 'KHQR' && !_khqrVerified) {
      await _verifyKhqr(total);
    }

    setState(() => _submitting = true);
    try {
      final order = await ref.read(apiServiceProvider).createOrder({
        'customerName': _nameCtrl.text.trim(),
        'customerPhone': _phoneCtrl.text.trim(),
        'customerEmail': _emailCtrl.text.trim(),
        'shippingAddress': {
          'province': _province,
          'district': _district,
          'detail': _addressCtrl.text.trim(),
        },
        'items': cart.items.map((e) => e.toJson()).toList(),
        'subtotal': cart.subtotal,
        'discountAmount': cart.discountAmount,
        'couponCode': cart.coupon?.code,
        'shippingFee': cart.shippingFeeFor(isPhnomPenh: isPP),
        'totalAmount': total,
        'paymentMethod': _paymentMethod,
        'paymentStatus': _paymentMethod == 'KHQR' ? 'Paid' : 'Pending',
        'transactionId': _khqrTxnId,
      });

      ref.read(lastOrderProvider.notifier).setOrder(order);
      ref.read(cartProvider.notifier).clear();

      if (mounted) {
        context.go('/order-confirmation');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final cart = ref.watch(cartProvider);
    final isPP = _province == 'Phnom Penh';
    final shippingFee = cart.shippingFeeFor(isPhnomPenh: isPP);
    final total = cart.grandTotalFor(isPhnomPenh: isPP);
    final districts = cambodiaDistricts[_province] ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('ការទូទាត់ និងដឹកជញ្ជូន', 'Checkout & Delivery')),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            // Customer Info
            Text(
              s.t('១. ព័ត៌មានអ្នកទទួល', '1. Recipient Information'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: s.t('ឈ្មោះពេញ *', 'Full Name *'),
                prefixIcon: const Icon(Icons.person_outline),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? s.t('សូមបញ្ចូលឈ្មោះ', 'Name is required')
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: s.t('លេខទូរស័ព្ទ *', 'Phone Number *'),
                hintText: '012 345 678',
                prefixIcon: const Icon(Icons.phone_outlined),
              ),
              validator: (v) => (v == null || v.trim().length < 8)
                  ? s.t('សូមបញ្ចូលលេខទូរស័ព្ទត្រឹមត្រូវ',
                      'Enter valid phone number')
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: s.t('អ៊ីមែល (មិនបាច់ក៏បាន)', 'Email (Optional)'),
                prefixIcon: const Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 20),

            // Cambodia Shipping Address
            Text(
              s.t('២. អាសយដ្ឋានដឹកជញ្ជូន (កម្ពុជា)',
                  '2. Cambodia Delivery Address'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _province,
              decoration: InputDecoration(
                labelText: s.t('រាជធានី / ខេត្ត', 'City / Province'),
                prefixIcon: const Icon(Icons.location_city_outlined),
              ),
              items: cambodiaProvinces
                  .map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(s.isKm ? p.km : p.en),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _province = v;
                  final nextDistricts = cambodiaDistricts[v] ?? [];
                  _district =
                      nextDistricts.isNotEmpty ? nextDistricts.first.id : '';
                });
              },
            ),
            if (districts.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: districts.any((d) => d.id == _district)
                    ? _district
                    : districts.first.id,
                decoration: InputDecoration(
                  labelText: s.t('ខណ្ឌ / ស្រុក', 'District / Khan'),
                  prefixIcon: const Icon(Icons.map_outlined),
                ),
                items: districts
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text(s.isKm ? d.km : d.en),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _district = v);
                },
              ),
            ],
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: s.t('ផ្ទះលេខ / ផ្លូវ / បុរី *',
                    'House No. / Street / Borey *'),
                prefixIcon: const Icon(Icons.home_outlined),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? s.t('សូមបញ្ចូលអាសយដ្ឋានលម្អិត', 'Address detail required')
                  : null,
            ),
            const SizedBox(height: 22),

            // Payment Method
            Text(
              s.t('៣. វិធីសាស្ត្រទូទាត់ប្រាក់', '3. Payment Method'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            _PaymentTile(
              selected: _paymentMethod == 'KHQR',
              icon: Icons.qr_code_2_rounded,
              title: 'KHQR (Bakong / ABA Pay / ACLEDA)',
              subtitle: s.t('ស្កេនភ្លាម បញ្ជាក់ស្វ័យប្រវត្តិ',
                  'Scan QR & instant verification'),
              onTap: () => setState(() => _paymentMethod = 'KHQR'),
            ),
            const SizedBox(height: 8),
            _PaymentTile(
              selected: _paymentMethod == 'COD',
              icon: Icons.local_shipping_outlined,
              title: s.t('ទូទាត់ពេលទទួលទំនិញ (COD)',
                  'Cash on Delivery (COD)'),
              subtitle: s.t('ទូទាត់សាច់ប្រាក់ផ្ទាល់ដល់អ្នកដឹកជញ្ជូន',
                  'Pay cash directly upon delivery'),
              onTap: () => setState(() => _paymentMethod = 'COD'),
            ),
            const SizedBox(height: 8),
            _PaymentTile(
              selected: _paymentMethod == 'BANK',
              icon: Icons.account_balance_rounded,
              title: s.t('ផ្ទេរប្រាក់តាមធនាគារ (Bank Transfer)',
                  'Direct Bank Transfer'),
              subtitle: 'ABA: 001 234 567 • STEPUP SHOES STORE',
              onTap: () => setState(() => _paymentMethod = 'BANK'),
            ),

            // KHQR Card Preview
            if (_paymentMethod == 'KHQR') ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'STEPUP SHOES • \$${total.toStringAsFixed(2)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      AppProductImage(
                        imagePath: AppConfig.khqrImageUrl,
                        height: 220,
                        fit: BoxFit.contain,
                        borderRadius: BorderRadius.circular(14),
                        fallbackAsset: 'assets/aba-khqr.jpg',
                      ),
                      const SizedBox(height: 12),
                      if (_khqrVerified)
                        Chip(
                          avatar: const Icon(Icons.check_circle,
                              color: AppColors.green),
                          label: Text(
                            s.t('បានផ្ទៀងផ្ទាត់ KHQR រួចរាល់!',
                                'KHQR Payment Verified!'),
                          ),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed:
                              _submitting ? null : () => _verifyKhqr(total),
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: Text(s.t('ផ្ទៀងផ្ទាត់ការទូទាត់ KHQR',
                              'Verify KHQR Payment')),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),

            // Order Summary
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(s.t('ទំនិញ (${cart.totalItemsCount})',
                            'Items (${cart.totalItemsCount})')),
                        Text('\$${cart.subtotal.toStringAsFixed(2)}'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(s.t('ដឹកជញ្ជូន ($_province)',
                            'Delivery ($_province)')),
                        Text(
                          shippingFee == 0
                              ? s.t('ឥតគិតថ្លៃ', 'FREE')
                              : '\$${shippingFee.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: shippingFee == 0 ? AppColors.green : null,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (cart.discountAmount > 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(s.t('បញ្ចុះតម្លៃ', 'Discount')),
                          Text(
                            '-\$${cart.discountAmount.toStringAsFixed(2)}',
                            style: const TextStyle(color: AppColors.green),
                          ),
                        ],
                      ),
                    ],
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.t('សរុបត្រូវទូទាត់', 'Total Amount'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        Text(
                          '\$${total.toStringAsFixed(2)}',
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
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _submitting ? null : _placeOrder,
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    )
                  : Text(
                      s.t(
                        'បញ្ជាក់ការបញ្ជាទិញ • \$${total.toStringAsFixed(2)}',
                        'Confirm Order • \$${total.toStringAsFixed(2)}',
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _PaymentTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected
              ? AppColors.primary.withValues(alpha: 0.1)
              : Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: selected
                ? AppColors.primary
                : Colors.grey.withValues(alpha: 0.25),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.primary : Colors.grey,
            ),
            const SizedBox(width: 10),
            Icon(
              icon,
              size: 20,
              color: selected ? AppColors.primary : Colors.grey,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
