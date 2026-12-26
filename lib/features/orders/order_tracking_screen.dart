import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/models.dart';
import '../../core/network/api_service.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_image.dart';

class OrderTrackingScreen extends ConsumerStatefulWidget {
  final String? initialQuery;
  const OrderTrackingScreen({super.key, this.initialQuery});

  @override
  ConsumerState<OrderTrackingScreen> createState() =>
      _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends ConsumerState<OrderTrackingScreen>
    with SingleTickerProviderStateMixin {
  final _queryCtrl = TextEditingController();
  late final AnimationController _pulseCtrl;
  StreamSubscription<OrderTrackingSnapshot>? _trackSub;

  bool _loading = false;
  bool _searched = false;
  String _activeQuery = '';
  List<OrderModel> _results = [];
  List<OrderModel> _recentOrders = [];
  TrackingConnectionMode _connectionMode = TrackingConnectionMode.connecting;
  DateTime? _lastUpdatedAt;

  static const _stages = ['Confirmed', 'Processing', 'Shipped', 'Delivered'];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _preloadRecentOrders();

    final initial = widget.initialQuery?.trim();
    if (initial != null && initial.isNotEmpty) {
      _queryCtrl.text = initial;
      _startLiveTracking(initial);
    } else {
      final lastOrder = ref.read(lastOrderProvider);
      if (lastOrder != null) {
        _queryCtrl.text = lastOrder.id;
        _startLiveTracking(lastOrder.id);
      }
    }
  }

  Future<void> _preloadRecentOrders() async {
    try {
      final list = await ref.read(apiServiceProvider).fetchAdminOrders();
      if (mounted && list.isNotEmpty) {
        setState(() => _recentOrders = list);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _trackSub?.cancel();
    _pulseCtrl.dispose();
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _startLiveTracking([String? overrideQuery]) async {
    final q = (overrideQuery ?? _queryCtrl.text).trim();
    if (q.isEmpty) return;

    final prevSub = _trackSub;
    _trackSub = null;
    if (prevSub != null) {
      await prevSub.cancel();
    }
    if (!mounted) return;

    setState(() {
      _activeQuery = q;
      _loading = true;
      _searched = true;
      _connectionMode = TrackingConnectionMode.connecting;
    });

    final api = ref.read(apiServiceProvider);
    _trackSub = api.watchOrderTracking(q).listen(
      (snapshot) {
        if (!mounted) return;
        setState(() {
          _results = snapshot.orders;
          _connectionMode = snapshot.mode;
          _lastUpdatedAt = snapshot.updatedAt;
          if (snapshot.mode != TrackingConnectionMode.connecting ||
              snapshot.orders.isNotEmpty) {
            _loading = false;
          }
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _loading = false);
      },
    );
  }

  Future<void> _manualRefresh() async {
    if (_activeQuery.isEmpty) {
      await _startLiveTracking();
      return;
    }
    final res = await ref.read(apiServiceProvider).trackOrder(_activeQuery);
    if (mounted) {
      setState(() {
        _results = res;
        _lastUpdatedAt = DateTime.now();
        _loading = false;
      });
    }
  }

  int _stageIndex(String status) {
    final lower = status.toLowerCase();
    if (lower == 'pending' || lower == 'confirmed') return 0;
    final idx = _stages.indexWhere((s) => s.toLowerCase() == lower);
    return idx == -1 ? 0 : idx;
  }

  String _stageLabel(String stage, dynamic s) {
    switch (stage) {
      case 'Confirmed':
        return s.t('បញ្ជាក់', 'Confirmed') as String;
      case 'Processing':
        return s.t('រៀបចំទំនិញ', 'Processing') as String;
      case 'Shipped':
        return s.t('ដឹកជញ្ជូន', 'Shipped') as String;
      case 'Delivered':
        return s.t('ប្រគល់ជូន', 'Delivered') as String;
      default:
        return stage;
    }
  }

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  String _formatEventTimestamp(String raw) {
    if (raw.isEmpty) return '';
    return raw.replaceAll('T', ' ').replaceAll('.000Z', '').replaceAll('Z', '');
  }

  List<String> _quickChips(OrderModel? lastOrder) {
    final ids = <String>[];
    if (lastOrder != null && lastOrder.id.isNotEmpty) {
      ids.add(lastOrder.id);
    }
    for (final ord in _recentOrders) {
      if (ord.id.isNotEmpty && !ids.contains(ord.id)) {
        ids.add(ord.id);
      }
      if (ids.length >= 4) break;
    }
    final localOrders = ref.read(apiServiceProvider).getLocalOrders();
    for (final ord in localOrders) {
      if (!ids.contains(ord.id)) {
        ids.add(ord.id);
      }
      if (ids.length >= 5) break;
    }
    for (final demo in const ['STEP-2026-8901', 'STEP-2026-8902']) {
      if (!ids.contains(demo)) ids.add(demo);
    }
    return ids.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lastOrder = ref.watch(lastOrderProvider);
    final quickIds = _quickChips(lastOrder);

    ref.listen<OrderModel?>(lastOrderProvider, (prev, next) {
      if (next != null && next.id != prev?.id && !_searched) {
        _queryCtrl.text = next.id;
        _startLiveTracking(next.id);
      }
    });

    final isLive = _connectionMode == TrackingConnectionMode.liveSse ||
        _connectionMode == TrackingConnectionMode.localLive;
    final badgeColor = isLive ? AppColors.green : AppColors.gold;
    final modeText = switch (_connectionMode) {
      TrackingConnectionMode.liveSse => s.t('ផ្សាយផ្ទាល់ LIVE', 'LIVE STREAM'),
      TrackingConnectionMode.polling => s.t('កំពុងធ្វើបច្ចុប្បន្នភាព', 'LIVE SYNC'),
      TrackingConnectionMode.localLive => s.t('ផ្សាយផ្ទាល់ LIVE', 'LIVE'),
      TrackingConnectionMode.connecting => s.t('កំពុងភ្ជាប់...', 'CONNECTING'),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('តាមដានការដឹកជញ្ជូន', 'Live Order Tracking')),
        actions: [
          if (_searched)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: badgeColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FadeTransition(
                        opacity: Tween<double>(begin: 0.35, end: 1.0)
                            .animate(_pulseCtrl),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: badgeColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        modeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: badgeColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_searched)
            IconButton(
              tooltip: s.t('ផ្ទុកឡើងវិញ', 'Refresh'),
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _manualRefresh,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _queryCtrl,
            onSubmitted: (_) => _startLiveTracking(),
            decoration: InputDecoration(
              labelText: s.t('លេខកូដ Order ID ឬ លេខទូរស័ព្ទ',
                  'Order ID or Phone Number'),
              hintText: 'STEP-2026-8901',
              prefixIcon: const Icon(Icons.local_shipping_outlined),
              suffixIcon: IconButton(
                icon: const Icon(Icons.search_rounded, color: AppColors.primary),
                onPressed: () => _startLiveTracking(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: quickIds
                .map(
                  (id) => ActionChip(
                    avatar: lastOrder?.id == id
                        ? const Icon(Icons.fiber_new_rounded,
                            size: 16, color: AppColors.primary)
                        : null,
                    label: Text('#$id'),
                    onPressed: () {
                      _queryCtrl.text = id;
                      _startLiveTracking(id);
                    },
                  ),
                )
                .toList(),
          ),
          if (_searched && _lastUpdatedAt != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.sensors_rounded, size: 14, color: badgeColor),
                const SizedBox(width: 6),
                Text(
                  s.t(
                    'តាមដានស្វ័យប្រវត្តិផ្ទាល់ • ធ្វើបច្ចុប្បន្នភាពម៉ោង ${_formatTime(_lastUpdatedAt!)}',
                    'Real-time auto-sync active • Last sync ${_formatTime(_lastUpdatedAt!)}',
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.color
                        ?.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (_loading && _results.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_searched && _results.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.search_off_rounded,
                      size: 42,
                      color: AppColors.gold,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.t(
                        'រកមិនឃើញការបញ្ជាទិញនេះទេ។ សូមពិនិត្យលេខកូដម្តងទៀត!',
                        'Order not found. Please check your Order ID or phone.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            )
          else
            ..._results.map((order) {
              final isCancelled =
                  order.orderStatus.toLowerCase() == 'cancelled';
              final activeStage = _stageIndex(order.orderStatus);
              final progressFraction = isCancelled
                  ? 0.0
                  : activeStage / (_stages.length - 1);

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '#${order.id}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                    color: AppColors.primary,
                                  ),
                                ),
                                if (order.trackingNumber != null &&
                                    order.trackingNumber!.isNotEmpty)
                                  Text(
                                    '${s.t('លេខដឹកជញ្ជូន', 'Tracking')}: ${order.trackingNumber}',
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.grey),
                                  ),
                              ],
                            ),
                          ),
                          Chip(
                            backgroundColor: (isCancelled
                                    ? AppColors.danger
                                    : AppColors.green)
                                .withValues(alpha: 0.14),
                            side: BorderSide(
                              color: (isCancelled
                                      ? AppColors.danger
                                      : AppColors.green)
                                  .withValues(alpha: 0.4),
                            ),
                            label: Text(
                              order.orderStatus,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: isCancelled
                                    ? AppColors.danger
                                    : AppColors.green,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${order.customerName} • ${order.customerPhone}'),
                      if (order.shippingAddress.isNotEmpty)
                        Text(
                          [
                            order.shippingAddress['detail'] ??
                                order.shippingAddress['streetAddress'],
                            order.shippingAddress['district'],
                            order.shippingAddress['province'],
                          ]
                              .where((e) => e != null && e.toString().isNotEmpty)
                              .join(', '),
                          style:
                              const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        '${s.t('សរុប', 'Total')}: \$${order.totalAmount.toStringAsFixed(2)} (${order.paymentMethod} • ${order.paymentStatus})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 18),

                      // Animated 4-Stage Visual Progress
                      if (!isCancelled) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: Stack(
                            children: [
                              Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.grey.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              LayoutBuilder(
                                builder: (context, constraints) =>
                                    AnimatedContainer(
                                  duration: const Duration(milliseconds: 450),
                                  curve: Curves.easeOutCubic,
                                  height: 4,
                                  width:
                                      constraints.maxWidth * progressFraction,
                                  decoration: BoxDecoration(
                                    color: AppColors.green,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: List.generate(_stages.length, (i) {
                            final done = i <= activeStage;
                            final isCurrent = i == activeStage;
                            return Expanded(
                              child: Column(
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 350),
                                    width: isCurrent ? 32 : 28,
                                    height: isCurrent ? 32 : 28,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: done
                                          ? AppColors.green
                                          : Colors.grey.withValues(alpha: 0.25),
                                      boxShadow: isCurrent
                                          ? [
                                              BoxShadow(
                                                color: AppColors.green
                                                    .withValues(alpha: 0.45),
                                                blurRadius: 10,
                                              )
                                            ]
                                          : null,
                                    ),
                                    child: Icon(
                                      done ? Icons.check : Icons.circle,
                                      size: done ? 16 : 8,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _stageLabel(_stages[i], s),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: done
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color:
                                          done ? AppColors.green : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ],

                      if (order.timeline.isNotEmpty) ...[
                        const Divider(height: 28),
                        Text(
                          s.t('កំណត់ត្រាដឹកជញ្ជូន', 'Activity Timeline'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        ...order.timeline.reversed.map(
                          (ev) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.check_circle_outline,
                                color: AppColors.primary, size: 20),
                            title: Text(ev.status,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                              [
                                if (ev.note.isNotEmpty) ev.note,
                                if (ev.timestamp.isNotEmpty)
                                  _formatEventTimestamp(ev.timestamp),
                              ].join('\n'),
                            ),
                          ),
                        ),
                      ],

                      if (order.items.isNotEmpty) ...[
                        const Divider(height: 28),
                        Text(
                          '${s.t('ទំនិញក្នុងកញ្ចប់ដឹកជញ្ជូន', 'Items in Package')} (${order.items.length})',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        ...order.items.map((item) {
                          final qty =
                              int.tryParse((item['quantity'] ?? 1).toString()) ??
                                  1;
                          final price =
                              double.tryParse((item['price'] ?? 0).toString()) ??
                                  0.0;
                          final img = item['image']?.toString();
                          final title = s.isKm &&
                                  item['khmerName'] != null &&
                                  item['khmerName'].toString().isNotEmpty
                              ? item['khmerName'].toString()
                              : (item['name']?.toString() ?? 'Shoe');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: AppProductImage(
                                    imagePath: img,
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13),
                                      ),
                                      Text(
                                        'Size ${item['size'] ?? '-'} • ${item['color'] ?? 'Standard'} • x$qty',
                                        style: const TextStyle(
                                            fontSize: 11, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '\$${(price * qty).toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
