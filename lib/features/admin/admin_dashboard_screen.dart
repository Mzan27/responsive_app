import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/models/models.dart';
import '../../core/network/telegram_service.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_image.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  Timer? _liveSyncTimer;
  Map<String, dynamic> _metrics = {};
  List<OrderModel> _orders = [];
  List<ProductModel> _products = [];
  List<Map<String, dynamic>> _coupons = [];
  List<TelegramLogEntry> _telegramLogs = [];
  final _botTokenCtrl = TextEditingController();
  final _chatIdCtrl = TextEditingController();
  bool _obscureBotToken = true;
  bool _sendingTelegram = false;
  bool _isSyncing = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
    _load();
    _liveSyncTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _silentSync(),
    );
  }

  @override
  void dispose() {
    _liveSyncTimer?.cancel();
    _tabCtrl.dispose();
    _botTokenCtrl.dispose();
    _chatIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _silentSync() async {
    if (!mounted || _loading || _isSyncing) return;
    _isSyncing = true;
    try {
      final api = ref.read(apiServiceProvider);
      final results = await Future.wait([
        api.fetchAdminDashboard(),
        api.fetchAdminOrders(),
        api.fetchProducts(),
        api.fetchAdminCoupons(),
        api.fetchTelegramLogs(),
      ]);
      if (!mounted) return;
      final dash = results[0] as Map<String, dynamic>;
      setState(() {
        _metrics = dash['metrics'] is Map
            ? Map<String, dynamic>.from(dash['metrics'] as Map)
            : _metrics;
        _orders = results[1] as List<OrderModel>;
        _products = results[2] as List<ProductModel>;
        _coupons = results[3] as List<Map<String, dynamic>>;
        _telegramLogs = results[4] as List<TelegramLogEntry>;
      });
    } catch (_) {
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = ref.read(apiServiceProvider);
    final results = await Future.wait([
      api.fetchAdminDashboard(),
      api.fetchAdminOrders(),
      api.fetchProducts(),
      api.fetchAdminCoupons(),
      api.fetchTelegramLogs(),
      api.loadTelegramConfig(),
    ]);
    if (mounted) {
      final dash = results[0] as Map<String, dynamic>;
      final tgConfig = results[5] as TelegramConfig;
      _botTokenCtrl.text = tgConfig.botToken;
      _chatIdCtrl.text = tgConfig.chatId;
      setState(() {
        _metrics = dash['metrics'] is Map
            ? Map<String, dynamic>.from(dash['metrics'] as Map)
            : {};
        _orders = results[1] as List<OrderModel>;
        _products = results[2] as List<ProductModel>;
        _coupons = results[3] as List<Map<String, dynamic>>;
        _telegramLogs = results[4] as List<TelegramLogEntry>;
        _loading = false;
      });
    }
  }

  Future<void> _sendTestTelegram({
    String? overrideToken,
    String? overrideChatId,
  }) async {
    if (_sendingTelegram) return;
    setState(() => _sendingTelegram = true);
    final s = ref.read(stringsProvider);
    try {
      final api = ref.read(apiServiceProvider);
      final res = await api.sendTestTelegram(
        overrideToken: overrideToken,
        overrideChatId: overrideChatId,
      );
      final logs = await api.fetchTelegramLogs();
      if (mounted) {
        setState(() => _telegramLogs = logs);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor:
                res.delivered ? AppColors.green : AppColors.danger,
            content: Row(
              children: [
                Icon(
                  res.delivered
                      ? Icons.check_circle_outline_rounded
                      : Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    res.delivered
                        ? s.t(
                            'បានផ្ញើសារសាកល្បងទៅ Telegram ជោគជ័យ!',
                            'Test Telegram alert delivered!',
                          )
                        : res.message,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingTelegram = false);
    }
  }

  Future<void> _changeOrderStatus(OrderModel order, String newStatus) async {
    final api = ref.read(apiServiceProvider);
    final tgRes =
        await api.updateOrderStatus(order.id, newStatus, order: order);
    final logs = await api.fetchTelegramLogs();
    final freshOrders = await api.fetchAdminOrders();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              tgRes.delivered ? AppColors.green : AppColors.gold,
          content: Text(
            tgRes.delivered
                ? 'Order #${order.id} → $newStatus (Telegram alert delivered)'
                : 'Order #${order.id} → $newStatus (${tgRes.message})',
          ),
        ),
      );
      setState(() {
        _telegramLogs = logs;
        _orders = freshOrders.isNotEmpty
            ? freshOrders
            : _orders
                .map((o) => o.id == order.id
                    ? o.copyWith(
                        orderStatus: newStatus,
                        telegramNotified:
                            o.telegramNotified || tgRes.delivered,
                      )
                    : o)
                .toList();
      });
    }
  }

  void _openProductForm({ProductModel? existing}) {
    final s = ref.read(stringsProvider);
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final kmCtrl = TextEditingController(text: existing?.khmerName ?? '');
    final priceCtrl =
        TextEditingController(text: existing?.price.toString() ?? '95');
    final origPriceCtrl = TextEditingController(
        text: existing?.originalPrice.toString() ?? '115');
    final stockCtrl =
        TextEditingController(text: existing?.stock.toString() ?? '20');
    final imgCtrl = TextEditingController(
      text: existing?.primaryImage ??
          'https://images.unsplash.com/photo-1600185365926-3a2ce3cdb9eb?auto=format&fit=crop&w=1000&q=85',
    );
    String brand = existing?.brand ?? 'Nike';
    String category = existing?.category ?? 'sneakers';
    bool uploadingImage = false;
    final picker = ImagePicker();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null
                      ? s.t('បន្ថែមស្បែកជើងថ្មី', 'Add New Shoe')
                      : s.t('កែប្រែស្បែកជើង', 'Edit Shoe'),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('ឈ្មោះ (English)', 'Shoe Name (EN)'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: kmCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('ឈ្មោះភាសាខ្មែរ', 'Khmer Name'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: const [
                          'Nike',
                          'Adidas',
                          'Puma',
                          'New Balance',
                          'Converse',
                          'StepUp Signature'
                        ].contains(brand)
                            ? brand
                            : 'Nike',
                        decoration:
                            InputDecoration(labelText: s.t('ម៉ាក', 'Brand')),
                        items: const [
                          'Nike',
                          'Adidas',
                          'Puma',
                          'New Balance',
                          'Converse',
                          'StepUp Signature',
                        ]
                            .map((b) =>
                                DropdownMenuItem(value: b, child: Text(b)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => brand = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: const [
                          'sneakers',
                          'formal',
                          'casual',
                          'sandals'
                        ].contains(category)
                            ? category
                            : 'sneakers',
                        decoration: InputDecoration(
                            labelText: s.t('ប្រភេទ', 'Category')),
                        items: const [
                          'sneakers',
                          'formal',
                          'casual',
                          'sandals',
                        ]
                            .map((c) =>
                                DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => category = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText: s.t('តម្លៃ (\$)', 'Price (\$)')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: origPriceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText: s.t('តម្លៃដើម (\$)', 'Old Price')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: stockCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            InputDecoration(labelText: s.t('ស្តុក', 'Stock')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: imgCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('តំណរូបភាពពិត (HTTPS URL)', 'Real Image URL'),
                  ),
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AppProductImage(
                        imagePath: imgCtrl.text.trim(),
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: uploadingImage
                                ? null
                                : () async {
                                    final picked = await picker.pickImage(
                                      source: ImageSource.gallery,
                                      maxWidth: 1200,
                                      imageQuality: 85,
                                    );
                                    if (picked == null) return;
                                    setSheetState(() => uploadingImage = true);
                                    try {
                                      final bytes = await picked.readAsBytes();
                                      final url = await ref
                                          .read(apiServiceProvider)
                                          .uploadAdminProductImage(
                                            bytes: bytes,
                                            fileName: picked.name,
                                          );
                                      imgCtrl.text = url;
                                    } finally {
                                      setSheetState(
                                          () => uploadingImage = false);
                                    }
                                  },
                            icon: const Icon(Icons.photo_library_outlined,
                                size: 17),
                            label: Text(uploadingImage
                                ? s.t('កំពុងផ្ទុក...', 'Uploading...')
                                : s.t('រូបពីទូរស័ព្ទ', 'Gallery')),
                          ),
                          OutlinedButton.icon(
                            onPressed: uploadingImage
                                ? null
                                : () async {
                                    final picked = await picker.pickImage(
                                      source: ImageSource.camera,
                                      maxWidth: 1200,
                                      imageQuality: 85,
                                    );
                                    if (picked == null) return;
                                    setSheetState(() => uploadingImage = true);
                                    try {
                                      final bytes = await picked.readAsBytes();
                                      final url = await ref
                                          .read(apiServiceProvider)
                                          .uploadAdminProductImage(
                                            bytes: bytes,
                                            fileName: picked.name,
                                          );
                                      imgCtrl.text = url;
                                    } finally {
                                      setSheetState(
                                          () => uploadingImage = false);
                                    }
                                  },
                            icon:
                                const Icon(Icons.camera_alt_outlined, size: 17),
                            label: Text(s.t('ថតរូប', 'Camera')),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      final price = double.tryParse(priceCtrl.text) ?? 95;
                      final orig =
                          double.tryParse(origPriceCtrl.text) ?? price;
                      final discount = orig > price
                          ? (((orig - price) / orig) * 100).round()
                          : 0;
                      final payload = {
                        'name': nameCtrl.text.trim(),
                        'khmerName': kmCtrl.text.trim().isEmpty
                            ? nameCtrl.text.trim()
                            : kmCtrl.text.trim(),
                        'brand': brand,
                        'category': category,
                        'price': price,
                        'originalPrice': orig,
                        'discountPercent': discount,
                        'stock': int.tryParse(stockCtrl.text) ?? 20,
                        'sizes': existing?.sizes ?? [39, 40, 41, 42, 43, 44],
                        'colors': existing?.colors ?? ['Black', 'White'],
                        'images': [imgCtrl.text.trim()],
                        'isFeatured': true,
                        'isNewArrival': true,
                        'badge': existing?.badge ?? 'NEW',
                      };
                      final api = ref.read(apiServiceProvider);
                      if (existing == null) {
                        final created = await api.createAdminProduct(payload);
                        setState(() => _products = [created, ..._products]);
                      } else {
                        final updated =
                            await api.updateAdminProduct(existing.id, payload);
                        setState(() {
                          _products = _products
                              .map((p) => p.id == existing.id ? updated : p)
                              .toList();
                        });
                      }
                      ref.invalidate(productsProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(s.t('រក្សាទុកស្បែកជើង', 'Save Shoe')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openCouponForm() {
    final s = ref.read(stringsProvider);
    final codeCtrl = TextEditingController();
    final valCtrl = TextEditingController(text: '15');
    final minCtrl = TextEditingController(text: '50');
    String type = 'percentage';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('បង្កើតកូដប្រូម៉ូសិនថ្មី', 'Create Promo Coupon'),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: codeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: s.t('កូដ (ឧ. KHMER15)', 'Code (e.g. KHMER15)'),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration:
                    InputDecoration(labelText: s.t('ប្រភេទបញ្ចុះ', 'Type')),
                items: [
                  DropdownMenuItem(
                      value: 'percentage',
                      child: Text(s.t('ភាគរយ (%)', 'Percentage (%)'))),
                  DropdownMenuItem(
                      value: 'fixed',
                      child: Text(s.t('ចំនួនទឹកប្រាក់ (\$)', 'Fixed (\$)'))),
                ],
                onChanged: (v) {
                  if (v != null) setSheetState(() => type = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: valCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                          labelText: s.t('តម្លៃបញ្ចុះ', 'Discount Value')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                          labelText: s.t('ទិញអប្បបរមា (\$)', 'Min Spend (\$)')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final code = codeCtrl.text.trim().toUpperCase();
                    if (code.isEmpty) return;
                    final created =
                        await ref.read(apiServiceProvider).createAdminCoupon({
                      'code': code,
                      'discountType': type,
                      'discountValue': double.tryParse(valCtrl.text) ?? 10,
                      'minSpend': double.tryParse(minCtrl.text) ?? 0,
                      'description': type == 'percentage'
                          ? 'បញ្ចុះ ${valCtrl.text}%'
                          : 'បញ្ចុះ \$${valCtrl.text}',
                    });
                    setState(() => _coupons = [created, ..._coupons]);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(s.t('បង្កើតកូដ', 'Save Coupon')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('ផ្ទាំងគ្រប់គ្រងរដ្ឋបាល', 'Admin Dashboard')),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: AppColors.green.withValues(alpha: 0.45)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 7, color: AppColors.green),
                  SizedBox(width: 4),
                  Text(
                    'LIVE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: AppColors.green,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Test Telegram Alert',
            icon: _sendingTelegram
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded, color: AppColors.secondary),
            onPressed: _sendingTelegram ? null : () => _sendTestTelegram(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          tabs: [
            Tab(text: s.t('ទិដ្ឋភាពទូទៅ', 'Overview')),
            Tab(text: s.t('ស្បែកជើង (${_products.length})', 'Shoes')),
            Tab(text: s.t('ការបញ្ជាទិញ (${_orders.length})', 'Orders')),
            Tab(text: s.t('កូដប្រូម៉ូសិន', 'Coupons')),
            Tab(text: 'Telegram Alert (${_telegramLogs.length})'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabCtrl,
              children: [
                // 1. Overview Tab
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.55,
                      children: [
                        _MetricCard(
                          label: s.t('ចំណូលសរុប', 'Total Sales'),
                          value: '\$${_metrics['totalSales'] ?? 0}',
                          icon: Icons.payments_outlined,
                          color: AppColors.green,
                        ),
                        _MetricCard(
                          label: s.t('ការបញ្ជាទិញសរុប', 'Total Orders'),
                          value: '${_orders.length}',
                          icon: Icons.shopping_bag_outlined,
                          color: AppColors.primary,
                        ),
                        _MetricCard(
                          label: s.t('ស្បែកជើងសរុប', 'Total Shoes'),
                          value: '${_products.length}',
                          icon: Icons.inventory_2_outlined,
                          color: AppColors.secondary,
                        ),
                        _MetricCard(
                          label: s.t('ជិតអស់ស្តុក (<15)', 'Low Stock (<15)'),
                          value:
                              '${_products.where((p) => p.stock < 15).length}',
                          icon: Icons.warning_amber_rounded,
                          color: AppColors.gold,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      s.t('ស្បែកជើងជិតអស់ស្តុក', 'Low Stock Alerts'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    ..._products.where((p) => p.stock < 15).map(
                          (p) => Card(
                            child: ListTile(
                              leading: AppProductImage(
                                imagePath: p.primaryImage,
                                width: 46,
                                height: 46,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              title: Text(s.isKm ? p.khmerName : p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              subtitle: Text(p.brand),
                              trailing: Chip(
                                label: Text('${p.stock} left',
                                    style: const TextStyle(
                                        color: AppColors.gold,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11)),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),

                // 2. Shoes CRUD Tab
                Scaffold(
                  floatingActionButton: FloatingActionButton.extended(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    onPressed: () => _openProductForm(),
                    icon: const Icon(Icons.add),
                    label: Text(s.t('បន្ថែមស្បែកជើង', 'Add Shoe')),
                  ),
                  body: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                    itemCount: _products.length,
                    itemBuilder: (_, idx) {
                      final p = _products[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: AppProductImage(
                            imagePath: p.primaryImage,
                            width: 52,
                            height: 52,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          title: Text(
                            s.isKm ? p.khmerName : p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${p.brand} • \$${p.price.toStringAsFixed(0)} • Stock: ${p.stock}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _openProductForm(existing: p),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: AppColors.danger),
                                onPressed: () async {
                                  await ref
                                      .read(apiServiceProvider)
                                      .deleteAdminProduct(p.id);
                                  setState(() => _products = _products
                                      .where((x) => x.id != p.id)
                                      .toList());
                                  ref.invalidate(productsProvider);
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // 3. Orders Management Tab
                Column(
                  children: [
                    if (_orders.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Row(
                          children: [
                            Text(
                              s.t(
                                'ការបញ្ជាទិញ (${_orders.length}) • ផ្សាយផ្ទាល់',
                                'Orders (${_orders.length}) • Live Sync',
                              ),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 14),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await ref
                                    .read(apiServiceProvider)
                                    .clearAllOrders();
                                if (mounted) {
                                  setState(() => _orders = []);
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(s.t(
                                        'បានសម្អាតប្រវត្តិការបញ្ជាទិញរួចរាល់',
                                        'Order history cleared',
                                      )),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.delete_sweep_outlined,
                                  size: 17, color: AppColors.danger),
                              label: Text(
                                s.t('សម្អាតប្រវត្តិ', 'Clear History'),
                                style: const TextStyle(color: AppColors.danger),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _orders.length,
                        itemBuilder: (_, idx) {
                          final order = _orders[idx];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        '#${order.id}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '\$${order.totalAmount.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w900),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                      '${order.customerName} • ${order.customerPhone}'),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Chip(
                                        label: Text(order.paymentMethod,
                                            style:
                                                const TextStyle(fontSize: 11)),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      const Spacer(),
                                      DropdownButton<String>(
                                        value: const [
                                          'Pending',
                                          'Confirmed',
                                          'Processing',
                                          'Shipped',
                                          'Delivered',
                                          'Cancelled'
                                        ].contains(order.orderStatus)
                                            ? order.orderStatus
                                            : 'Confirmed',
                                        items: const [
                                          'Pending',
                                          'Confirmed',
                                          'Processing',
                                          'Shipped',
                                          'Delivered',
                                          'Cancelled',
                                        ]
                                            .map((st) => DropdownMenuItem(
                                                value: st, child: Text(st)))
                                            .toList(),
                                        onChanged: (val) {
                                          if (val != null) {
                                            _changeOrderStatus(order, val);
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),

                // 4. Coupons Tab
                Scaffold(
                  floatingActionButton: FloatingActionButton.extended(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    onPressed: _openCouponForm,
                    icon: const Icon(Icons.add),
                    label: Text(s.t('បង្កើតកូដថ្មី', 'New Coupon')),
                  ),
                  body: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                    itemCount: _coupons.length,
                    itemBuilder: (_, idx) {
                      final c = _coupons[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const Icon(
                              Icons.confirmation_number_outlined,
                              color: AppColors.primary),
                          title: Text(
                            c['code']?.toString() ?? '',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: AppColors.primary),
                          ),
                          subtitle: Text(c['description']?.toString() ?? ''),
                          trailing: Text(
                            'Min \$${c['minSpend'] ?? 0}',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // 5. Telegram Alerts & Logs Tab
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.send_rounded,
                                    color: AppColors.secondary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    s.t('ការកំណត់ Telegram Bot Alert',
                                        'Telegram Bot Alert Settings'),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.t(
                                'រាល់ការបញ្ជាទិញថ្មី ឬប្តូរស្ថានភាព នឹងផ្ញើសារចូល Telegram ម្ចាស់ហាងភ្លាមៗ។',
                                'New orders and status updates will automatically alert your Telegram.',
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _botTokenCtrl,
                              obscureText: _obscureBotToken,
                              decoration: InputDecoration(
                                labelText: 'Telegram Bot Token (@BotFather)',
                                prefixIcon: const Icon(Icons.key_outlined),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscureBotToken
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined),
                                  onPressed: () => setState(() =>
                                      _obscureBotToken = !_obscureBotToken),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _chatIdCtrl,
                              decoration: InputDecoration(
                                labelText: s.t(
                                  'Telegram Chat ID (@userinfobot ឬ Group ID)',
                                  'Telegram Chat ID',
                                ),
                                prefixIcon:
                                    const Icon(Icons.chat_bubble_outline),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _sendingTelegram
                                        ? null
                                        : () async {
                                            final token =
                                                _botTokenCtrl.text.trim();
                                            final chatId =
                                                _chatIdCtrl.text.trim();
                                            await ref
                                                .read(apiServiceProvider)
                                                .saveTelegramConfig(
                                                  botToken: token,
                                                  chatId: chatId,
                                                );
                                            await _sendTestTelegram(
                                              overrideToken: token,
                                              overrideChatId: chatId,
                                            );
                                          },
                                    icon: const Icon(Icons.send_rounded,
                                        size: 17),
                                    label: Text(
                                      s.t(
                                        'រក្សាទុក & ផ្ញើសារសាកល្បង',
                                        'Save & Test Alert',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.t(
                              'កំណត់ត្រាផ្ញើសារ (${_telegramLogs.length})',
                              'Notification Logs (${_telegramLogs.length})',
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (_telegramLogs.isNotEmpty)
                          TextButton.icon(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await ref
                                  .read(apiServiceProvider)
                                  .clearTelegramLogs();
                              if (mounted) {
                                setState(() => _telegramLogs = []);
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(s.t(
                                      'បានសម្អាតប្រវត្តិ Telegram រួចរាល់',
                                      'Telegram history cleared',
                                    )),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.delete_sweep_outlined,
                                size: 18, color: AppColors.danger),
                            label: Text(
                              s.t('សម្អាតប្រវត្តិ', 'Clear History'),
                              style: const TextStyle(color: AppColors.danger),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_telegramLogs.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              const Icon(Icons.notifications_off_outlined,
                                  size: 36, color: AppColors.secondary),
                              const SizedBox(height: 8),
                              Text(
                                s.t(
                                  'មិនទាន់មានកំណត់ត្រា Telegram នៅឡើយទេ។ ចុច «រក្សាទុក & ផ្ញើសារសាកល្បង» ដើម្បីតេស្ត!',
                                  'No Telegram logs yet. Tap "Save & Test Alert" above!',
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ..._telegramLogs.map(
                        (log) => Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      log.delivered
                                          ? Icons.check_circle_rounded
                                          : Icons.warning_amber_rounded,
                                      size: 16,
                                      color: log.delivered
                                          ? AppColors.green
                                          : AppColors.gold,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        log.status,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: log.delivered
                                              ? AppColors.secondary
                                              : AppColors.gold,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.delete_outline,
                                          size: 18),
                                      onPressed: () async {
                                        await ref
                                            .read(apiServiceProvider)
                                            .deleteTelegramLog(log.id);
                                        if (mounted) {
                                          setState(() => _telegramLogs =
                                              _telegramLogs
                                                  .where((e) => e.id != log.id)
                                                  .toList());
                                        }
                                      },
                                    ),
                                  ],
                                ),
                                if (log.orderId.isNotEmpty)
                                  Text(
                                    '#${log.orderId} • ${log.timestamp.replaceFirst('T', ' ').split('.').first}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Text(
                                  log.message,
                                  style: const TextStyle(
                                      fontSize: 12, height: 1.45),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 24),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
