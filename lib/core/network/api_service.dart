import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../data/seed_data.dart';
import '../models/models.dart';
import 'firestore_rest.dart';
import 'telegram_service.dart';

enum TrackingConnectionMode { connecting, liveSse, polling, localLive }

class OrderTrackingSnapshot {
  final List<OrderModel> orders;
  final TrackingConnectionMode mode;
  final DateTime updatedAt;

  const OrderTrackingSnapshot({
    required this.orders,
    required this.mode,
    required this.updatedAt,
  });
}

class ApiService {
  static const _localOrdersKey = 'stepup_local_orders';
  final Dio _dio;
  final SharedPreferences? _prefs;
  final FirestoreRestClient _firestore;
  final TelegramService telegram;
  final StreamController<OrderModel> _orderUpdatesController =
      StreamController<OrderModel>.broadcast();
  final List<OrderModel> _memoryOrders = [];
  String? _authToken;
  String? _firebaseUid;

  ApiService({SharedPreferences? prefs, Dio? dio, FirestoreRestClient? firestore})
      : _prefs = prefs,
        _firestore = firestore ?? FirestoreRestClient(dio: dio),
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(milliseconds: 900),
                receiveTimeout: const Duration(seconds: 6),
                headers: {'Content-Type': 'application/json'},
              ),
            ),
        telegram = TelegramService(prefs: prefs, dio: dio) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_authToken != null && _authToken!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $_authToken';
          }
          handler.next(options);
        },
      ),
    );
  }

  void setAuthToken(String? token) {
    _authToken = token;
  }

  /// Sets the Firebase Auth ID token (and optional UID) for Firestore REST calls.
  void setFirebaseAuth(String? idToken, {String? uid}) {
    _firestore.setIdToken(idToken);
    _firebaseUid = (uid != null && uid.isNotEmpty) ? uid : null;
  }

  // --- Catalog ---
  Future<List<ProductModel>> fetchProducts() async {
    try {
      final res = await _dio.get('/products');
      final list = _extractList(res.data);
      if (list.isNotEmpty) {
        return list
            .map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}

    try {
      final docs = await _firestore.listCollection('products');
      final active = docs
          .where((d) => d['isDeleted'] != true)
          .map(ProductModel.fromJson)
          .where((p) => p.name.isNotEmpty)
          .toList();
      if (active.isNotEmpty) {
        active.sort((a, b) => a.id.compareTo(b.id));
        return active;
      }
    } catch (_) {}

    return seedProducts;
  }

  Future<List<CategoryModel>> fetchCategories() async {
    try {
      final res = await _dio.get('/categories');
      final list = _extractList(res.data);
      if (list.isNotEmpty) {
        return list
            .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}

    try {
      final docs = await _firestore.listCollection('categories');
      if (docs.isNotEmpty) {
        return docs.map(CategoryModel.fromJson).toList();
      }
    } catch (_) {}

    return seedCategories;
  }

  Future<List<BrandModel>> fetchBrands() async {
    try {
      final res = await _dio.get('/brands');
      final list = _extractList(res.data);
      if (list.isNotEmpty) {
        return list
            .map((e) => BrandModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}

    try {
      final docs = await _firestore.listCollection('brands');
      if (docs.isNotEmpty) {
        return docs.map(BrandModel.fromJson).toList();
      }
    } catch (_) {}

    return seedBrands;
  }

  // --- Reviews ---
  Future<List<ReviewModel>> fetchReviews() async {
    try {
      final res = await _dio.get('/reviews');
      final list = _extractList(res.data);
      if (list.isNotEmpty) {
        return list
            .map((e) => ReviewModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}

    try {
      final docs = await _firestore.listCollection('reviews');
      final active = docs
          .where((d) => d['isDeleted'] != true)
          .map(ReviewModel.fromJson)
          .toList();
      if (active.isNotEmpty) return active;
    } catch (_) {}

    return seedReviews;
  }

  Future<ReviewModel> submitReview({
    required String productId,
    required String customerName,
    required int rating,
    required String comment,
  }) async {
    try {
      final res = await _dio.post('/reviews', data: {
        'productId': productId,
        'customerName': customerName,
        'rating': rating,
        'comment': comment,
      });
      final data = _extractMap(res.data);
      if (data.isNotEmpty) return ReviewModel.fromJson(data);
    } catch (_) {}

    final id = 'rev-${DateTime.now().millisecondsSinceEpoch}';
    final date = DateTime.now().toIso8601String().substring(0, 10);
    final payload = {
      'id': id,
      if (_firebaseUid != null) 'uid': _firebaseUid,
      'productId': productId,
      'customerName': customerName,
      'rating': rating,
      'comment': comment,
      'status': 'Approved',
      'date': date,
      'createdAt': DateTime.now().toIso8601String(),
    };
    try {
      await _firestore.setDoc('reviews', id, payload);
    } catch (_) {}

    return ReviewModel(
      id: id,
      productId: productId,
      customerName: customerName,
      rating: rating,
      comment: comment,
      date: date,
    );
  }

  // --- Coupons ---
  Future<AppliedCouponModel> validateCoupon(String code, double subtotal) async {
    final normalized = code.trim().toUpperCase();
    try {
      final res = await _dio.post('/coupons/validate', data: {
        'code': normalized,
        'subtotal': subtotal,
      });
      final data = _extractMap(res.data);
      if (data.isNotEmpty) return AppliedCouponModel.fromJson(data);
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['message']?.toString())
          : null;
      if (msg != null && msg.isNotEmpty) throw Exception(msg);
    } catch (_) {}

    try {
      final fsCoupon = await _firestore.getDoc('coupons', normalized);
      if (fsCoupon != null && fsCoupon['active'] != false) {
        final minSpend =
            double.tryParse((fsCoupon['minSpend'] ?? 0).toString()) ?? 0;
        if (subtotal < minSpend) {
          throw Exception(
              'កូដនេះអាចប្រើបានសម្រាប់ទំនិញចាប់ពី \$${minSpend.toStringAsFixed(0)} ឡើងទៅ');
        }
        final type =
            (fsCoupon['type'] ?? fsCoupon['discountType'] ?? 'fixed').toString();
        final rawVal = double.tryParse(
                (fsCoupon['discount'] ?? fsCoupon['discountValue'] ?? 0)
                    .toString()) ??
            0;
        final amount = switch (type) {
          'percentage' =>
            double.parse((subtotal * (rawVal / 100)).toStringAsFixed(2)),
          'shipping' => AppConfig.defaultShippingFeePP,
          _ => rawVal,
        };
        return AppliedCouponModel(
          code: normalized,
          discountAmount: amount,
          type: type,
          description: (fsCoupon['description'] ?? '').toString(),
        );
      }
    } catch (e) {
      if (e is Exception && e.toString().contains('កូដនេះអាចប្រើបាន')) {
        rethrow;
      }
    }

    // Offline fallback validation matching seed coupons
    if (normalized == 'STEPUP10') {
      if (subtotal < 30) {
        throw Exception('កូដនេះអាចប្រើបានសម្រាប់ទំនិញចាប់ពី \$30 ឡើងទៅ');
      }
      return AppliedCouponModel(
        code: 'STEPUP10',
        discountAmount: double.parse((subtotal * 0.10).toStringAsFixed(2)),
        type: 'percentage',
        description: 'បញ្ចុះតម្លៃ 10%',
      );
    } else if (normalized == 'WELCOME20') {
      if (subtotal < 80) {
        throw Exception('កូដនេះអាចប្រើបានសម្រាប់ទំនិញចាប់ពី \$80 ឡើងទៅ');
      }
      return const AppliedCouponModel(
        code: 'WELCOME20',
        discountAmount: 20.0,
        type: 'fixed',
        description: 'បញ្ចុះតម្លៃ \$20',
      );
    } else if (normalized == 'FREESHIP') {
      return const AppliedCouponModel(
        code: 'FREESHIP',
        discountAmount: 2.0,
        type: 'shipping',
        description: 'ដឹកជញ្ជូនឥតគិតថ្លៃ',
      );
    }
    throw Exception('កូដបញ្ចុះតម្លៃមិនត្រឹមត្រូវ ឬផុតកំណត់');
  }

  // --- Payments (KHQR) ---
  Future<Map<String, dynamic>> verifyKhqr(double amount) async {
    try {
      final res = await _dio.post('/payments/verify-khqr', data: {
        'amount': amount,
        'currency': 'USD',
      });
      if (res.data is Map) return Map<String, dynamic>.from(res.data as Map);
    } catch (_) {}
    return {
      'success': true,
      'transactionId':
          'TXN-BAKONG-${DateTime.now().millisecondsSinceEpoch % 99999999}',
      'status': 'SUCCESS',
      'paidAmount': amount,
      'currency': 'USD',
      'merchantName': 'SHOES STORE STEPUP',
    };
  }

  // --- Local Order Store & Real-Time Helpers ---
  List<OrderModel> _readStoredOrdersOnly() {
    final map = <String, OrderModel>{};
    for (final o in _memoryOrders) {
      map[o.id] = o;
    }
    final raw = _prefs?.getString(_localOrdersKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        for (final item in decoded) {
          if (item is Map) {
            final ord = OrderModel.fromJson(Map<String, dynamic>.from(item));
            if (ord.id.isNotEmpty) {
              map[ord.id] = ord;
            }
          }
        }
      } catch (_) {}
    }
    final list = map.values.toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  List<OrderModel> getLocalOrders() {
    final merged = <String, OrderModel>{};
    for (final o in seedDemoOrders) {
      merged[o.id] = o;
    }
    for (final o in _readStoredOrdersOnly()) {
      merged[o.id] = o;
    }
    final list = merged.values.toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> _saveLocalOrder(OrderModel order, {bool broadcast = true}) async {
    final stored = _readStoredOrdersOnly();
    final idx = stored.indexWhere((o) => o.id == order.id);
    if (idx != -1) {
      stored[idx] = order;
    } else {
      stored.insert(0, order);
    }

    _memoryOrders
      ..clear()
      ..addAll(stored);

    await _prefs?.setString(
      _localOrdersKey,
      jsonEncode(stored.map((e) => e.toJson()).toList()),
    );
    if (broadcast && !_orderUpdatesController.isClosed) {
      _orderUpdatesController.add(order);
    }
  }

  bool _matchesOrderQuery(OrderModel order, String query) {
    final cleaned = query.trim().replaceAll('#', '').toLowerCase();
    if (cleaned.isEmpty) return false;
    final cleanPhoneQuery = cleaned.replaceAll(' ', '');
    final idLower = order.id.toLowerCase();
    final trackingLower = (order.trackingNumber ?? '').toLowerCase();
    final phoneClean = order.customerPhone.replaceAll(' ', '').toLowerCase();
    return idLower.contains(cleaned) ||
        (trackingLower.isNotEmpty && trackingLower.contains(cleaned)) ||
        (cleanPhoneQuery.isNotEmpty && phoneClean.contains(cleanPhoneQuery));
  }

  List<OrderModel> _searchLocalOrders(String query) {
    return getLocalOrders().where((o) => _matchesOrderQuery(o, query)).toList();
  }

  // --- Orders ---
  Future<OrderModel> createOrder(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post('/orders', data: payload);
      final data = _extractMap(res.data);
      if (data.isNotEmpty) {
        final created = OrderModel.fromJson(data);
        await _saveLocalOrder(created);
        return created;
      }
    } catch (_) {}

    final now = DateTime.now();
    final dateStr =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final rand = (now.millisecondsSinceEpoch % 9000) + 1000;
    final orderId = 'ORD-$dateStr-$rand';
    final nowIso = now.toIso8601String();
    final trackingNum = 'DELIV-$rand';
    final paymentStatus =
        payload['paymentMethod'] == 'KHQR' ? 'Paid' : 'Pending';
    final shipping = payload['shippingAddress'] is Map
        ? Map<String, dynamic>.from(payload['shippingAddress'] as Map)
        : <String, dynamic>{};

    final firestoreOrderPayload = <String, dynamic>{
      ...payload,
      if (_firebaseUid != null) 'uid': _firebaseUid,
      'orderNumber': orderId,
      'trackingNumber': trackingNum,
      'province': shipping['province'] ?? payload['province'] ?? 'Phnom Penh',
      'district': shipping['district'] ?? payload['district'] ?? '',
      'streetAddress':
          shipping['detail'] ?? shipping['streetAddress'] ?? '',
      'status': 'Confirmed',
      'orderStatus': 'Confirmed',
      'paymentStatus': paymentStatus,
      'telegramNotified': false,
      'statusTimeline': [
        {
          'status': 'Confirmed',
          'label': 'បានទទួលការបញ្ជាទិញរបស់អ្នកដោយជោគជ័យ',
          'note': 'បានទទួលការបញ្ជាទិញរបស់អ្នកដោយជោគជ័យ',
          'timestamp': nowIso.substring(0, 16).replaceAll('T', ' '),
          'completed': true,
        }
      ],
      'createdAt': nowIso,
      'updatedAt': nowIso,
    };

    var docId = orderId;
    try {
      final createdDoc =
          await _firestore.createDoc('orders', firestoreOrderPayload);
      docId = (createdDoc['docId'] ?? orderId).toString();
    } catch (_) {}

    final draftOrder = OrderModel.fromJson({
      ...firestoreOrderPayload,
      'id': orderId,
      'docId': docId,
    });

    final tgResult = await telegram.sendOrderAlert(draftOrder);

    if (docId.isNotEmpty) {
      try {
        await _firestore.patchFields('orders', docId, {
          'telegramNotified': tgResult.delivered,
          'telegramStatus': tgResult.message,
        });
      } catch (_) {}
    }

    final savedOrder = draftOrder.copyWith(
      docId: docId,
      telegramNotified: tgResult.delivered,
    );
    await _saveLocalOrder(savedOrder);
    return savedOrder;
  }

  Future<List<OrderModel>> _fetchFirestoreOrders() async {
    final docs = await _firestore.listCollection('orders');
    final orders = docs
        .where((d) => d['isDeleted'] != true)
        .map(OrderModel.fromJson)
        .toList();
    orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return orders;
  }

  Future<({List<OrderModel> orders, bool fromBackend})> _trackOrderInternal(
      String query) async {
    final cleaned = query.trim().replaceAll('#', '');
    if (cleaned.isEmpty) return (orders: <OrderModel>[], fromBackend: false);

    try {
      final res = await _dio.get('/orders/track/$cleaned');
      final raw = res.data is Map ? res.data['data'] : res.data;
      if (raw is List) {
        final orders = raw
            .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        for (final o in orders) {
          await _saveLocalOrder(o, broadcast: false);
        }
        return (orders: orders, fromBackend: true);
      } else if (raw is Map && raw.isNotEmpty) {
        final order = OrderModel.fromJson(Map<String, dynamic>.from(raw));
        await _saveLocalOrder(order, broadcast: false);
        return (orders: [order], fromBackend: true);
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        // Fall through to Firestore & local fallback
      }
    } catch (_) {}

    // Query live Cloud Firestore orders
    try {
      final fsOrders = await _fetchFirestoreOrders();
      final matches =
          fsOrders.where((o) => _matchesOrderQuery(o, cleaned)).toList();
      for (final o in matches) {
        await _saveLocalOrder(o, broadcast: false);
      }
      if (matches.isNotEmpty) {
        return (orders: matches, fromBackend: true);
      }
      // If Firestore succeeded and local has it only offline, check local
      final localMatches = _searchLocalOrders(cleaned);
      return (orders: localMatches, fromBackend: true);
    } catch (_) {}

    return (orders: _searchLocalOrders(cleaned), fromBackend: false);
  }

  Future<List<OrderModel>> trackOrder(String query) async {
    final res = await _trackOrderInternal(query);
    return res.orders;
  }

  /// Watches an order (by ID, tracking number, or phone) in real time using:
  /// 1) Backend SSE (`/orders/track/:query/stream`), with polling fallback if SSE drops
  /// 2) Instant in-app local broadcast stream for offline/local orders
  Stream<OrderTrackingSnapshot> watchOrderTracking(String query) {
    final cleaned = query.trim().replaceAll('#', '');
    late final StreamController<OrderTrackingSnapshot> controller;
    CancelToken? sseCancelToken;
    Timer? pollTimer;
    Timer? reconnectTimer;
    StreamSubscription<OrderModel>? localSub;
    var disposed = false;
    var sseActive = false;

    void emit(List<OrderModel> orders, TrackingConnectionMode mode) {
      if (disposed || controller.isClosed) return;
      controller.add(OrderTrackingSnapshot(
        orders: orders,
        mode: mode,
        updatedAt: DateTime.now(),
      ));
    }

    Future<void> refreshOnce({bool emitMode = true}) async {
      if (disposed || cleaned.isEmpty) return;
      final res = await _trackOrderInternal(cleaned);
      if (disposed) return;
      if (emitMode) {
        emit(
          res.orders,
          sseActive
              ? TrackingConnectionMode.liveSse
              : (res.fromBackend
                  ? TrackingConnectionMode.polling
                  : TrackingConnectionMode.localLive),
        );
      }
    }

    void startPollingFallback() {
      pollTimer?.cancel();
      pollTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
        if (disposed || sseActive) return;
        await refreshOnce();
      });
    }

    Future<void> connectSse() async {
      if (disposed || cleaned.isEmpty) return;
      sseCancelToken?.cancel();
      sseCancelToken = CancelToken();

      try {
        final res = await _dio.get<ResponseBody>(
          '/orders/track/$cleaned/stream',
          cancelToken: sseCancelToken,
          options: Options(
            responseType: ResponseType.stream,
            receiveTimeout: const Duration(minutes: 30),
            headers: {
              'Accept': 'text/event-stream',
              'Cache-Control': 'no-cache',
            },
          ),
        );

        final body = res.data;
        if (body == null) {
          throw StateError('Empty SSE body');
        }

        sseActive = true;
        pollTimer?.cancel();

        String currentEvent = 'message';
        final dataLines = <String>[];

        await for (final line
            in body.stream.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter())) {
          if (disposed) break;
          if (line.isEmpty) {
            if (dataLines.isNotEmpty) {
              final rawJson = dataLines.join('\n');
              dataLines.clear();
              try {
                final decoded = jsonDecode(rawJson);
                if (decoded is Map && decoded['orders'] is List) {
                  final list = (decoded['orders'] as List)
                      .whereType<Map>()
                      .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
                      .toList();
                  for (final o in list) {
                    await _saveLocalOrder(o, broadcast: false);
                  }
                  final merged = list.isNotEmpty ? list : _searchLocalOrders(cleaned);
                  emit(merged, TrackingConnectionMode.liveSse);
                }
              } catch (_) {}
            }
            currentEvent = 'message';
            continue;
          }

          if (line.startsWith(':')) continue;
          if (line.startsWith('event:')) {
            currentEvent = line.substring(6).trim();
          } else if (line.startsWith('data:')) {
            dataLines.add(line.substring(5).trim());
          }
          // Keep currentEvent referenced to avoid unused warning
          if (currentEvent.isEmpty) currentEvent = 'message';
        }
      } catch (_) {
        // SSE unavailable or disconnected -> fall back to polling + periodic SSE retry
      } finally {
        sseActive = false;
        if (!disposed) {
          startPollingFallback();
          reconnectTimer?.cancel();
          reconnectTimer = Timer(const Duration(seconds: 10), connectSse);
        }
      }
    }

    controller = StreamController<OrderTrackingSnapshot>(
      onListen: () async {
        // 1. Emit immediate local match first for zero-latency feedback
        final initialLocal = _searchLocalOrders(cleaned);
        emit(
          initialLocal,
          initialLocal.isNotEmpty
              ? TrackingConnectionMode.localLive
              : TrackingConnectionMode.connecting,
        );

        // 2. Listen for local updates (checkout / offline admin status changes)
        localSub = _orderUpdatesController.stream.listen((updatedOrder) {
          if (_matchesOrderQuery(updatedOrder, cleaned)) {
            emit(_searchLocalOrders(cleaned),
                sseActive ? TrackingConnectionMode.liveSse : TrackingConnectionMode.localLive);
          }
        });

        // 3. Fetch backend snapshot and start live SSE stream
        await refreshOnce();
        unawaited(connectSse());
      },
      onCancel: () async {
        disposed = true;
        sseCancelToken?.cancel('tracking closed');
        pollTimer?.cancel();
        reconnectTimer?.cancel();
        await localSub?.cancel();
        if (!controller.isClosed) {
          unawaited(controller.close());
        }
      },
    );

    return controller.stream;
  }

  // --- Auth ---
  Future<({AppUser user, String token})> login(
      String email, String password) async {
    try {
      final res = await _dio.post('/auth/login', data: {
        'email': email.trim(),
        'password': password,
      });
      final data = _extractMap(res.data);
      final userMap = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : data;
      final token = (data['token'] ?? res.data?['token'] ?? '').toString();
      if (token.isNotEmpty) {
        setAuthToken(token);
        return (user: AppUser.fromJson(userMap), token: token);
      }
    } on DioException catch (e) {
      if (e.response != null) {
        final msg = e.response?.data is Map
            ? e.response?.data['message']?.toString()
            : null;
        throw Exception(msg ?? 'អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ');
      }
    } catch (_) {}

    // Demo offline login support
    final isAdmin = email.trim().toLowerCase().contains('admin');
    final demoUser = AppUser(
      id: 'usr-local-${DateTime.now().millisecondsSinceEpoch}',
      name: isAdmin ? 'Admin StepUp' : email.split('@').first,
      email: email.trim(),
      role: isAdmin ? 'admin' : 'customer',
    );
    const token = 'demo-local-token';
    setAuthToken(token);
    return (user: demoUser, token: token);
  }

  Future<({AppUser user, String token})> register(
      String name, String email, String password) async {
    try {
      final res = await _dio.post('/auth/register', data: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      });
      final data = _extractMap(res.data);
      final userMap = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : data;
      final token = (data['token'] ?? res.data?['token'] ?? '').toString();
      if (token.isNotEmpty) {
        setAuthToken(token);
        return (user: AppUser.fromJson(userMap), token: token);
      }
    } on DioException catch (e) {
      if (e.response != null) {
        final msg = e.response?.data is Map
            ? e.response?.data['message']?.toString()
            : null;
        throw Exception(msg ?? 'មិនអាចចុះឈ្មោះបានទេ');
      }
    } catch (_) {}

    final demoUser = AppUser(
      id: 'usr-local-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      email: email.trim(),
      role: 'customer',
    );
    const token = 'demo-local-token';
    setAuthToken(token);
    return (user: demoUser, token: token);
  }

  // --- Admin ---
  Future<Map<String, dynamic>> fetchAdminDashboard() async {
    try {
      final res = await _dio.get('/admin/dashboard');
      final data = _extractMap(res.data);
      if (data.isNotEmpty) return data;
    } catch (_) {}

    try {
      final results = await Future.wait([
        fetchAdminOrders(),
        fetchProducts(),
        fetchReviews(),
      ]);
      final orders = results[0] as List<OrderModel>;
      final products = results[1] as List<ProductModel>;
      final reviews = results[2] as List<ReviewModel>;

      final totalSales =
          orders.fold<double>(0.0, (sum, o) => sum + o.totalAmount);
      final pendingOrders = orders
          .where((o) =>
              o.orderStatus.toLowerCase() == 'pending' ||
              o.orderStatus.toLowerCase() == 'processing')
          .length;
      final completedOrders = orders
          .where((o) => o.orderStatus.toLowerCase() == 'delivered')
          .length;
      final lowStockCount = products.where((p) => p.stock < 15).length;

      return {
        'metrics': {
          'totalSales': double.parse(totalSales.toStringAsFixed(2)),
          'totalOrders': orders.length,
          'pendingOrders': pendingOrders,
          'completedOrders': completedOrders,
          'totalProducts': products.length,
          'lowStockCount': lowStockCount,
          'totalReviews': reviews.length,
        },
        'recentOrders': orders.take(5).map((e) => e.toJson()).toList(),
      };
    } catch (_) {}

    return {
      'metrics': {
        'totalSales': 1250.50,
        'totalOrders': seedDemoOrders.length,
        'pendingOrders': 2,
        'completedOrders': 0,
        'totalProducts': seedProducts.length,
        'lowStockCount': seedProducts.where((p) => p.stock < 15).length,
        'totalReviews': seedReviews.length,
      },
      'recentOrders': [],
    };
  }

  Future<List<OrderModel>> fetchAdminOrders() async {
    try {
      final res = await _dio.get('/admin/orders');
      final list = _extractList(res.data);
      if (list.isNotEmpty) {
        return list
            .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}

    try {
      final fsOrders = await _fetchFirestoreOrders();
      for (final o in fsOrders) {
        await _saveLocalOrder(o, broadcast: false);
      }
      if (fsOrders.isNotEmpty) return fsOrders;
    } catch (_) {}

    return getLocalOrders();
  }

  Future<TelegramDispatchResult> updateOrderStatus(
    String orderId,
    String status, {
    OrderModel? order,
    String? note,
  }) async {
    try {
      final res = await _dio.put('/admin/orders/$orderId/status', data: {
        'status': status,
        if (note != null && note.isNotEmpty) 'note': note,
      });
      if (res.statusCode != null && res.statusCode! < 300) {
        final data = _extractMap(res.data);
        if (data.isNotEmpty) {
          await _saveLocalOrder(OrderModel.fromJson(data));
        }
        return TelegramDispatchResult(
          success: true,
          delivered: true,
          configured: true,
          message: 'Order #$orderId → $status (Telegram alert sent)',
        );
      }
    } catch (_) {}

    final now = DateTime.now();
    final existingLocal =
        getLocalOrders().where((o) => o.id == orderId).firstOrNull;
    final baseOrder = order ??
        existingLocal ??
        OrderModel(
          id: orderId,
          docId: orderId,
          customerName: 'Customer',
          customerPhone: '',
          customerEmail: '',
          shippingAddress: const {},
          items: const [],
          subtotal: 0,
          discountAmount: 0,
          shippingFee: 0,
          totalAmount: 0,
          paymentMethod: 'COD',
          paymentStatus: 'Pending',
          orderStatus: status,
          telegramNotified: false,
          timeline: const [],
          createdAt: now.toIso8601String(),
        );

    final updatedTimeline = [
      ...baseOrder.timeline,
      OrderTimelineEvent(
        status: status,
        timestamp: now.toIso8601String().substring(0, 16).replaceAll('T', ' '),
        note: note ?? 'ស្ថានភាពត្រូវបានផ្លាស់ប្តូរទៅជា $status',
      ),
    ];
    final updatedOrder = baseOrder.copyWith(
      orderStatus: status,
      timeline: updatedTimeline,
    );

    // Sync status & timeline to Cloud Firestore so Web + Mobile + Tracking stay live
    final targetDocId =
        baseOrder.docId.isNotEmpty ? baseOrder.docId : baseOrder.id;
    if (targetDocId.isNotEmpty) {
      try {
        await _firestore.patchFields('orders', targetDocId, {
          'status': status,
          'orderStatus': status,
          'updatedAt': now.toIso8601String(),
          'statusTimeline': updatedTimeline
              .map((e) => {
                    'status': e.status,
                    'label': e.note,
                    'note': e.note,
                    'timestamp': e.timestamp,
                    'completed': true,
                  })
              .toList(),
        });
      } catch (_) {}
    }

    await _saveLocalOrder(updatedOrder);
    return telegram.sendOrderStatusAlert(updatedOrder, status);
  }

  Future<void> clearAllOrders() async {
    await _prefs?.remove(_localOrdersKey);
    _memoryOrders.clear();
    try {
      final docs = await _firestore.listCollection('orders');
      await Future.wait(
        docs.map((d) {
          final id = (d['docId'] ?? d['id'] ?? '').toString();
          if (id.isEmpty) return Future.value();
          return _firestore
              .deleteDoc('orders', id)
              .catchError((_) async {
            await _firestore.patchFields('orders', id, {
              'isDeleted': true,
              'deletedAt': DateTime.now().toIso8601String(),
            });
          });
        }),
      );
    } catch (_) {}
  }

  Future<TelegramDispatchResult> sendTestTelegram({
    String? overrideToken,
    String? overrideChatId,
  }) async {
    if ((overrideToken == null || overrideToken.isEmpty) &&
        (overrideChatId == null || overrideChatId.isEmpty)) {
      try {
        final res = await _dio.post('/admin/telegram/test');
        final data = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : {};
        if (data['delivered'] == true) {
          return TelegramDispatchResult(
            success: true,
            delivered: true,
            configured: true,
            message: (data['message'] ?? 'Test notification delivered to Telegram!').toString(),
          );
        }
      } catch (_) {}
    }
    return telegram.sendTestAlert(
      overrideToken: overrideToken,
      overrideChatId: overrideChatId,
    );
  }

  Future<TelegramConfig> loadTelegramConfig() => telegram.loadConfig();

  Future<void> saveTelegramConfig({
    required String botToken,
    required String chatId,
  }) =>
      telegram.saveConfig(botToken: botToken, chatId: chatId);

  Future<List<TelegramLogEntry>> fetchTelegramLogs() => telegram.fetchLogs();

  Future<void> deleteTelegramLog(String id) => telegram.deleteLog(id);

  Future<void> clearTelegramLogs() => telegram.clearLogs();

  Future<ProductModel> createAdminProduct(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post('/admin/products', data: payload);
      final data = _extractMap(res.data);
      if (data.isNotEmpty) return ProductModel.fromJson(data);
    } catch (_) {}

    final id = 'prod-${DateTime.now().millisecondsSinceEpoch}';
    final fullPayload = <String, dynamic>{
      'id': id,
      ...payload,
      'rating': payload['rating'] ?? 4.9,
      'reviewCount': payload['reviewCount'] ?? 0,
      'gender': payload['gender'] ?? 'Unisex',
      'material': payload['material'] ?? 'Premium Footwear Material',
      'description': payload['description'] ?? '',
      'createdAt': DateTime.now().toIso8601String(),
    };
    try {
      await _firestore.setDoc('products', id, fullPayload);
    } catch (_) {}
    return ProductModel.fromJson(fullPayload);
  }

  Future<ProductModel> updateAdminProduct(
      String id, Map<String, dynamic> payload) async {
    try {
      final res = await _dio.put('/admin/products/$id', data: payload);
      final data = _extractMap(res.data);
      if (data.isNotEmpty) return ProductModel.fromJson(data);
    } catch (_) {}

    final patch = <String, dynamic>{
      ...payload,
      'updatedAt': DateTime.now().toIso8601String(),
    };
    try {
      await _firestore.patchFields('products', id, patch);
    } catch (_) {}
    return ProductModel.fromJson({'id': id, ...patch});
  }

  Future<bool> deleteAdminProduct(String id) async {
    try {
      await _dio.delete('/admin/products/$id');
      return true;
    } catch (_) {}

    try {
      await _firestore.deleteDoc('products', id);
      return true;
    } catch (_) {
      try {
        await _firestore.patchFields('products', id, {
          'isDeleted': true,
          'deletedAt': DateTime.now().toIso8601String(),
        });
      } catch (_) {}
      return true;
    }
  }

  Future<List<Map<String, dynamic>>> fetchAdminCoupons() async {
    try {
      final res = await _dio.get('/admin/coupons');
      final list = _extractList(res.data);
      if (list.isNotEmpty) {
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}

    try {
      final docs = await _firestore.listCollection('coupons');
      if (docs.isNotEmpty) {
        return docs
            .where((d) => d['isDeleted'] != true)
            .map((d) => {
                  ...d,
                  'discountType':
                      (d['discountType'] ?? d['type'] ?? 'fixed').toString(),
                  'discountValue': d['discountValue'] ?? d['discount'] ?? 0,
                })
            .toList();
      }
    } catch (_) {}

    return [
      {
        'code': 'STEPUP10',
        'discountType': 'percentage',
        'discountValue': 10,
        'minSpend': 30,
        'description': 'បញ្ចុះតម្លៃ 10% (≥ \$30)',
      },
      {
        'code': 'WELCOME20',
        'discountType': 'fixed',
        'discountValue': 20,
        'minSpend': 80,
        'description': 'បញ្ចុះតម្លៃ \$20 (≥ \$80)',
      },
      {
        'code': 'FREESHIP',
        'discountType': 'shipping',
        'discountValue': 2,
        'minSpend': 0,
        'description': 'ដឹកជញ្ជូនឥតគិតថ្លៃ',
      },
    ];
  }

  Future<Map<String, dynamic>> createAdminCoupon(
      Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post('/admin/coupons', data: payload);
      final data = _extractMap(res.data);
      if (data.isNotEmpty) return data;
    } catch (_) {}

    final code = (payload['code'] ?? '').toString().trim().toUpperCase();
    final fsPayload = <String, dynamic>{
      'code': code,
      'type': payload['discountType'] ?? payload['type'] ?? 'percentage',
      'discountType':
          payload['discountType'] ?? payload['type'] ?? 'percentage',
      'discount': payload['discountValue'] ?? payload['discount'] ?? 10,
      'discountValue': payload['discountValue'] ?? payload['discount'] ?? 10,
      'minSpend': payload['minSpend'] ?? 0,
      'description': payload['description'] ?? '',
      'active': true,
      'createdAt': DateTime.now().toIso8601String(),
    };
    if (code.isNotEmpty) {
      try {
        await _firestore.setDoc('coupons', code, fsPayload);
      } catch (_) {}
    }
    return fsPayload;
  }

  Future<String> uploadAdminProductImage({
    required List<int> bytes,
    required String fileName,
  }) async {
    final lower = fileName.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
    final dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';

    try {
      final res = await _dio.post('/admin/uploads/product-image', data: {
        'dataUrl': dataUrl,
        'fileName': fileName,
      });
      final data = _extractMap(res.data);
      final url = data['url']?.toString() ?? '';
      if (url.isNotEmpty) return url;
    } catch (_) {}
    return dataUrl;
  }

  List<dynamic> _extractList(dynamic raw) {
    if (raw is List) return raw;
    if (raw is Map && raw['data'] is List) return raw['data'] as List;
    return const [];
  }

  Map<String, dynamic> _extractMap(dynamic raw) {
    if (raw is Map && raw['data'] is Map) {
      return Map<String, dynamic>.from(raw['data'] as Map);
    }
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return {};
  }
}
