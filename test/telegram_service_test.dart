import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:responsive_app/core/models/models.dart';
import 'package:responsive_app/core/network/telegram_service.dart';

class _FakeTelegramAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  int responseCode = 200;
  Map<String, dynamic> responseBody = {'ok': true};

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{"ok": ${responseBody['ok']}, "description": "${responseBody['description'] ?? ''}"}',
      responseCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  test('TelegramService saves config, sends order alert, and clears logs',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final adapter = _FakeTelegramAdapter();
    final dio = Dio()..httpClientAdapter = adapter;

    final service = TelegramService(prefs: prefs, dio: dio);
    await service.saveConfig(
      botToken: '12345:TEST_TOKEN',
      chatId: '5405390858',
    );

    final config = await service.loadConfig();
    expect(config.botToken, '12345:TEST_TOKEN');
    expect(config.chatId, '5405390858');

    const order = OrderModel(
      id: 'ORD-20261217-1001',
      customerName: 'Sokha',
      customerPhone: '012 888 999',
      customerEmail: 'sokha@example.com',
      shippingAddress: {
        'province': 'Phnom Penh',
        'district': 'Tuol Kouk',
        'detail': 'St. 315',
      },
      items: [
        {
          'name': 'Nike Air Force 1',
          'size': 42,
          'color': 'White',
          'quantity': 1,
          'price': 115.0,
        },
      ],
      subtotal: 115.0,
      discountAmount: 0,
      shippingFee: 0,
      totalAmount: 115.0,
      paymentMethod: 'KHQR',
      paymentStatus: 'Paid',
      orderStatus: 'Confirmed',
      telegramNotified: false,
      timeline: [],
      createdAt: '2026-12-17T04:00:00Z',
    );

    final result = await service.sendOrderAlert(order);
    expect(result.delivered, isTrue);

    final tgReq = adapter.requests.firstWhere(
      (r) => r.uri.host == 'api.telegram.org',
    );
    expect(tgReq.uri.toString(),
        contains('api.telegram.org/bot12345%3ATEST_TOKEN/sendMessage'));
    final body = tgReq.data as Map<String, dynamic>;
    expect(body['chat_id'], '5405390858');
    expect(body['text'].toString(), contains('#ORD-20261217-1001'));
    expect(body['text'].toString(), contains('Nike Air Force 1'));

    final logs = await service.fetchLogs();
    expect(logs.length, 1);
    expect(logs.first.delivered, isTrue);

    await service.clearLogs();
    final afterClear = await service.fetchLogs();
    expect(afterClear, isEmpty);
  });
}
