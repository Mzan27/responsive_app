import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:responsive_app/core/network/api_service.dart';
import 'package:responsive_app/core/providers/app_providers.dart';
import 'package:responsive_app/features/orders/order_tracking_screen.dart';

class _OfflineAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
      error: 'Offline test mode',
    );
  }
}

void main() {
  test('ApiService persists created order and streams real-time status updates',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dio = Dio()..httpClientAdapter = _OfflineAdapter();
    final api = ApiService(prefs: prefs, dio: dio);

    final created = await api.createOrder({
      'customerName': 'Sok Dara',
      'customerPhone': '012888777',
      'customerEmail': 'dara@example.com',
      'shippingAddress': {
        'province': 'Phnom Penh',
        'district': 'Tuol Kouk',
        'detail': 'St. 315',
      },
      'items': [
        {
          'productId': 'prod-1',
          'name': 'Nike Air VaporMax',
          'size': 42,
          'color': 'Black',
          'quantity': 1,
          'price': 135.0,
        }
      ],
      'subtotal': 135.0,
      'discountAmount': 0.0,
      'shippingFee': 0.0,
      'totalAmount': 135.0,
      'paymentMethod': 'KHQR',
    });

    expect(created.id, startsWith('ORD-'));

    final found = await api.trackOrder(created.id);
    expect(found, hasLength(1));
    expect(found.first.id, created.id);
    expect(found.first.orderStatus, 'Confirmed');

    final statuses = <String>[];
    final completer = Completer<void>();
    final sub = api.watchOrderTracking(created.id).listen((snap) {
      if (snap.orders.isNotEmpty) {
        final st = snap.orders.first.orderStatus;
        if (statuses.isEmpty || statuses.last != st) {
          statuses.add(st);
        }
        if (st == 'Shipped' && !completer.isCompleted) {
          completer.complete();
        }
      }
    });

    await Future<void>.delayed(const Duration(milliseconds: 50));
    await api.updateOrderStatus(created.id, 'Shipped', note: 'Out for delivery');
    await completer.future.timeout(const Duration(seconds: 2));

    expect(statuses, containsAllInOrder(['Confirmed', 'Shipped']));
    await sub.cancel();
  });

  testWidgets('OrderTrackingScreen updates live when order status changes',
      (WidgetTester tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => Directory.systemTemp.path,
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dio = Dio()..httpClientAdapter = _OfflineAdapter();
    final api = ApiService(prefs: prefs, dio: dio);

    final created = await tester.runAsync(() => api.createOrder({
          'customerName': 'Malis Chan',
          'customerPhone': '012999111',
          'customerEmail': 'malis@example.com',
          'shippingAddress': {'province': 'Phnom Penh', 'district': 'Chamkarmon'},
          'items': [
            {
              'productId': 'prod-2',
              'name': 'Adidas UltraBoost',
              'size': 41,
              'color': 'Core Black',
              'quantity': 1,
              'price': 125.0,
            }
          ],
          'subtotal': 125.0,
          'discountAmount': 0.0,
          'shippingFee': 0.0,
          'totalAmount': 125.0,
          'paymentMethod': 'COD',
        }));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          apiServiceProvider.overrideWithValue(api),
        ],
        child: MaterialApp(
          home: OrderTrackingScreen(initialQuery: created!.id),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('#${created.id}'), findsWidgets);
    expect(find.text('Confirmed'), findsWidgets);

    await tester.runAsync(() => api.updateOrderStatus(
          created.id,
          'Delivered',
          note: 'Delivered to customer',
        ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Delivered'), findsWidgets);
    expect(find.textContaining('Delivered to customer'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }, timeout: const Timeout(Duration(seconds: 15)));
}
