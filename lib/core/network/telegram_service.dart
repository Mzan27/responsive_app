import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/models.dart';

class TelegramConfig {
  final String botToken;
  final String chatId;
  final String storeName;

  const TelegramConfig({
    required this.botToken,
    required this.chatId,
    required this.storeName,
  });

  bool get isConfigured => botToken.isNotEmpty && chatId.isNotEmpty;
}

class TelegramLogEntry {
  final String id;
  final String orderId;
  final String eventType;
  final String chatId;
  final String message;
  final String status;
  final bool delivered;
  final String timestamp;

  const TelegramLogEntry({
    required this.id,
    required this.orderId,
    required this.eventType,
    required this.chatId,
    required this.message,
    required this.status,
    required this.delivered,
    required this.timestamp,
  });

  factory TelegramLogEntry.fromJson(Map<String, dynamic> json) {
    final statusStr = (json['status'] ?? '').toString();
    final statusLower = statusStr.toLowerCase();
    final inferredDelivered = json['delivered'] is bool
        ? json['delivered'] as bool
        : (statusLower.contains('delivered') &&
            !statusLower.contains('fail') &&
            !statusLower.contains('not configured'));

    return TelegramLogEntry(
      id: (json['id'] ?? '').toString(),
      orderId: (json['orderId'] ?? json['order_id'] ?? 'SYSTEM').toString(),
      eventType: (json['eventType'] ?? 'ALERT').toString(),
      chatId: (json['chatId'] ?? json['recipient'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      status: statusStr,
      delivered: inferredDelivered,
      timestamp: (json['timestamp'] ?? json['createdAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'orderId': orderId,
        'eventType': eventType,
        'chatId': chatId,
        'message': message,
        'status': status,
        'delivered': delivered,
        'timestamp': timestamp,
      };
}

class TelegramDispatchResult {
  final bool success;
  final bool delivered;
  final bool configured;
  final String message;
  final TelegramLogEntry? log;

  const TelegramDispatchResult({
    required this.success,
    required this.delivered,
    required this.configured,
    required this.message,
    this.log,
  });
}

class TelegramService {
  static const _tokenKey = 'stepup_telegram_bot_token';
  static const _chatIdKey = 'stepup_telegram_chat_id';
  static const _logsKey = 'stepup_telegram_logs';

  final Dio _dio;
  final SharedPreferences? prefs;

  TelegramService({this.prefs, Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
              ),
            );

  String _escapeHtml(Object? value) {
    return (value ?? '')
        .toString()
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }

  String _money(num amount) => '\$${amount.toStringAsFixed(2)}';

  String _formatDate(String? raw) {
    final dt = (raw != null && raw.isNotEmpty)
        ? DateTime.tryParse(raw)?.toLocal() ?? DateTime.now()
        : DateTime.now();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm:$ss';
  }

  String _readFirestoreString(Map<String, dynamic> fields, String key) {
    final entry = fields[key];
    if (entry is Map && entry['stringValue'] != null) {
      return entry['stringValue'].toString().trim();
    }
    return '';
  }

  Future<TelegramConfig> loadConfig({
    String? overrideToken,
    String? overrideChatId,
  }) async {
    String botToken = (overrideToken ?? '').trim();
    String chatId = (overrideChatId ?? '').trim();
    String storeName = AppConfig.storeName;

    if (botToken.isEmpty) {
      botToken = (prefs?.getString(_tokenKey) ?? '').trim();
    }
    if (chatId.isEmpty) {
      chatId = (prefs?.getString(_chatIdKey) ?? '').trim();
    }

    if (botToken.isEmpty || chatId.isEmpty) {
      try {
        final res = await _dio.get<Map<String, dynamic>>(
          '${AppConfig.firestoreBaseUrl}/settings/store',
        );
        final fields = res.data?['fields'];
        if (fields is Map) {
          final map = Map<String, dynamic>.from(fields);
          final fsToken = _readFirestoreString(map, 'telegramBotToken');
          final fsChatId = _readFirestoreString(map, 'telegramChatId');
          final fsStoreName = _readFirestoreString(map, 'storeName');
          if (botToken.isEmpty && fsToken.isNotEmpty) botToken = fsToken;
          if (chatId.isEmpty && fsChatId.isNotEmpty) chatId = fsChatId;
          if (fsStoreName.isNotEmpty) storeName = fsStoreName;
        }
      } catch (_) {}
    }

    if (botToken.isEmpty) botToken = AppConfig.envTelegramBotToken.trim();
    if (chatId.isEmpty) chatId = AppConfig.envTelegramChatId.trim();

    return TelegramConfig(
      botToken: botToken,
      chatId: chatId,
      storeName: storeName,
    );
  }

  Future<void> saveConfig({
    required String botToken,
    required String chatId,
  }) async {
    final cleanToken = botToken.trim();
    final cleanChatId = chatId.trim();

    await prefs?.setString(_tokenKey, cleanToken);
    await prefs?.setString(_chatIdKey, cleanChatId);

    // Best-effort sync to Firestore settings/store so Web & Mobile stay aligned
    try {
      await _dio.patch(
        '${AppConfig.firestoreBaseUrl}/settings/store'
        '?updateMask.fieldPaths=telegramBotToken'
        '&updateMask.fieldPaths=telegramChatId',
        data: {
          'fields': {
            'telegramBotToken': {'stringValue': cleanToken},
            'telegramChatId': {'stringValue': cleanChatId},
          },
        },
      );
    } catch (_) {}
  }

  Future<TelegramDispatchResult> sendTestAlert({
    String? overrideToken,
    String? overrideChatId,
  }) async {
    final config = await loadConfig(
      overrideToken: overrideToken,
      overrideChatId: overrideChatId,
    );
    final nowIso = DateTime.now().toIso8601String();
    final testCode =
        'TEST-${(DateTime.now().millisecondsSinceEpoch % 10000).toString().padLeft(4, '0')}';

    final html = [
      '✅ <b>សាកល្បងការតភ្ជាប់ Telegram Bot - ${_escapeHtml(config.storeName)} (Mobile)</b>',
      '━━━━━━━━━━━━━━━━━━━━',
      '🧪 <b>លេខកូដសាកល្បង:</b> <code>#$testCode</code>',
      '🤖 <b>ស្ថានភាព Bot:</b> តភ្ជាប់ជោគជ័យ (Connected)',
      '📱 ប្រព័ន្ធ Mobile រួចរាល់សម្រាប់ផ្ញើដំណឹងការបញ្ជាទិញភ្លាមៗ (Real-time)។',
      '📅 <b>កាលបរិច្ឆេទ:</b> ${_escapeHtml(_formatDate(nowIso))}',
    ].join('\n');

    final plain = [
      '✅ សាកល្បងការតភ្ជាប់ Telegram Bot - ${config.storeName} (Mobile)',
      '🧪 លេខកូដសាកល្បង: #$testCode',
      '🤖 ស្ថានភាព Bot: តភ្ជាប់ជោគជ័យ (Connected)',
      '📅 កាលបរិច្ឆេទ: ${_formatDate(nowIso)}',
    ].join('\n');

    return _dispatch(
      config: config,
      htmlText: html,
      plainText: plain,
      orderId: testCode,
      eventType: 'TEST',
    );
  }

  Future<TelegramDispatchResult> sendOrderAlert(OrderModel order) async {
    final config = await loadConfig();
    final orderCode = order.id.startsWith('#') ? order.id : '#${order.id}';
    final addr = order.shippingAddress;
    final addressParts = [
      addr['detail'] ?? addr['streetAddress'],
      addr['district'],
      addr['province'],
    ]
        .map((e) => (e ?? '').toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final addressText =
        addressParts.isNotEmpty ? addressParts.join(', ') : 'Phnom Penh';

    final itemsHtml = order.items.isEmpty
        ? '• គ្មានមុខទំនិញ'
        : order.items.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final item = entry.value;
            final name = _escapeHtml(item['name'] ?? item['khmerName'] ?? 'Shoe');
            final size = _escapeHtml(item['size'] != null ? 'EU ${item['size']}' : 'N/A');
            final color = _escapeHtml(item['color'] ?? 'Default');
            final qty = int.tryParse((item['quantity'] ?? item['qty'] ?? 1).toString()) ?? 1;
            final price = double.tryParse((item['price'] ?? 0).toString()) ?? 0.0;
            return '$idx. <b>$name</b>\n   ទំហំ: $size | ពណ៌: $color | ចំនួន: x$qty — <b>${_money(price * qty)}</b>';
          }).join('\n');

    final itemsPlain = order.items.isEmpty
        ? '• គ្មានមុខទំនិញ'
        : order.items.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final item = entry.value;
            final name = (item['name'] ?? item['khmerName'] ?? 'Shoe').toString();
            final size = item['size'] != null ? 'EU ${item['size']}' : 'N/A';
            final color = (item['color'] ?? 'Default').toString();
            final qty = int.tryParse((item['quantity'] ?? item['qty'] ?? 1).toString()) ?? 1;
            final price = double.tryParse((item['price'] ?? 0).toString()) ?? 0.0;
            return '$idx. $name ($size | $color) x$qty — ${_money(price * qty)}';
          }).join('\n');

    final html = [
      '🛒 <b>មានការបញ្ជាទិញថ្មីពី Mobile App! - ${_escapeHtml(config.storeName)}</b>',
      '━━━━━━━━━━━━━━━━━━━━',
      '🆔 <b>លេខកូដ:</b> <code>${_escapeHtml(orderCode)}</code>',
      '📅 <b>កាលបរិច្ឆេទ:</b> ${_escapeHtml(_formatDate(order.createdAt))}',
      '',
      '👤 <b>ព័ត៌មានអតិថិជន:</b>',
      '• ឈ្មោះ: ${_escapeHtml(order.customerName)}',
      '• លេខទូរស័ព្ទ: ${_escapeHtml(order.customerPhone)}',
      if (order.customerEmail.trim().isNotEmpty)
        '• អ៊ីមែល: ${_escapeHtml(order.customerEmail)}',
      '',
      '📍 <b>អាសយដ្ឋានដឹកជញ្ជូន:</b>',
      _escapeHtml(addressText),
      '',
      '💳 <b>ការទូទាត់ & ស្ថានភាព:</b>',
      '• វិធីទូទាត់: <b>${_escapeHtml(order.paymentMethod.toUpperCase())}</b>',
      '• ស្ថានភាពទូទាត់: <code>${_escapeHtml(order.paymentStatus)}</code>',
      '• ស្ថានភាពដឹកជញ្ជូន: <code>${_escapeHtml(order.orderStatus)}</code>',
      '',
      '👟 <b>ទំនិញដែលបានកុម្ម៉ង់ (${order.items.length}):</b>',
      itemsHtml,
      '',
      '━━━━━━━━━━━━━━━━━━━━',
      '• តម្លៃទំនិញសរុប: ${_money(order.subtotal)}',
      if (order.discountAmount > 0)
        '• បញ្ចុះតម្លៃ${order.couponCode != null ? ' (${_escapeHtml(order.couponCode)})' : ''}: -${_money(order.discountAmount)}',
      '• សេវាដឹកជញ្ជូន: ${_money(order.shippingFee)}',
      '💰 <b>សរុបត្រូវបង់: ${_money(order.totalAmount)}</b>',
    ].join('\n');

    final plain = [
      '🛒 មានការបញ្ជាទិញថ្មីពី Mobile App! - ${config.storeName}',
      '🆔 លេខកូដ: $orderCode',
      '👤 អតិថិជន: ${order.customerName} (${order.customerPhone})',
      '📍 អាសយដ្ឋាន: $addressText',
      '💳 ការទូទាត់: ${order.paymentMethod} (${order.paymentStatus})',
      '👟 ទំនិញ:\n$itemsPlain',
      '💰 សរុបត្រូវបង់: ${_money(order.totalAmount)}',
    ].join('\n');

    return _dispatch(
      config: config,
      htmlText: html,
      plainText: plain,
      orderId: order.id,
      eventType: 'NEW_ORDER',
    );
  }

  Future<TelegramDispatchResult> sendOrderStatusAlert(
    OrderModel order,
    String newStatus, {
    String note = '',
  }) async {
    final config = await loadConfig();
    final orderCode = order.id.startsWith('#') ? order.id : '#${order.id}';
    final nowStr = _formatDate(null);

    final html = [
      '🚚 <b>បច្ចុប្បន្នភាពការបញ្ជាទិញ - ${_escapeHtml(config.storeName)}</b>',
      '━━━━━━━━━━━━━━━━━━━━',
      '🆔 <b>លេខកូដ:</b> <code>${_escapeHtml(orderCode)}</code>',
      '🔄 <b>ស្ថានភាពថ្មី:</b> <b>${_escapeHtml(newStatus)}</b>',
      '👤 <b>អតិថិជន:</b> ${_escapeHtml(order.customerName)} (${_escapeHtml(order.customerPhone)})',
      '💰 <b>សរុបត្រូវបង់:</b> ${_money(order.totalAmount)}',
      if (note.trim().isNotEmpty)
        '📝 <b>កំណត់សម្គាល់:</b> ${_escapeHtml(note.trim())}',
      '📅 <b>កាលបរិច្ឆេទ:</b> ${_escapeHtml(nowStr)}',
    ].join('\n');

    final plain = [
      '🚚 បច្ចុប្បន្នភាពការបញ្ជាទិញ - ${config.storeName}',
      '🆔 លេខកូដ: $orderCode',
      '🔄 ស្ថានភាពថ្មី: $newStatus',
      '👤 អតិថិជន: ${order.customerName} (${order.customerPhone})',
      '💰 សរុបត្រូវបង់: ${_money(order.totalAmount)}',
    ].join('\n');

    return _dispatch(
      config: config,
      htmlText: html,
      plainText: plain,
      orderId: order.id,
      eventType: 'STATUS_UPDATE',
    );
  }

  Future<TelegramDispatchResult> _dispatch({
    required TelegramConfig config,
    required String htmlText,
    required String plainText,
    required String orderId,
    required String eventType,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final logId = 'tg-${DateTime.now().millisecondsSinceEpoch}';

    if (!config.isConfigured) {
      final missing = <String>[
        if (config.botToken.isEmpty) 'Bot Token',
        if (config.chatId.isEmpty) 'Chat ID',
      ];
      final reason =
          'មិនទាន់បានកំណត់ Telegram ${missing.join(' និង ')} ក្នុងការកំណត់ Telegram ឡើយ';
      final log = TelegramLogEntry(
        id: logId,
        orderId: orderId,
        eventType: eventType,
        chatId: config.chatId.isEmpty ? 'Not configured' : config.chatId,
        message: plainText,
        status: 'Not Configured (Missing ${missing.join(' & ')})',
        delivered: false,
        timestamp: nowIso,
      );
      await _persistLog(log);
      return TelegramDispatchResult(
        success: false,
        delivered: false,
        configured: false,
        message: reason,
        log: log,
      );
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        'https://api.telegram.org/bot${Uri.encodeComponent(config.botToken)}/sendMessage',
        data: {
          'chat_id': config.chatId,
          'text': htmlText,
          'parse_mode': 'HTML',
          'disable_web_page_preview': true,
        },
        options: Options(validateStatus: (s) => s != null && s < 600),
      );

      final data = response.data ?? <String, dynamic>{};
      final ok = response.statusCode == 200 && data['ok'] == true;

      if (ok) {
        final log = TelegramLogEntry(
          id: logId,
          orderId: orderId,
          eventType: eventType,
          chatId: config.chatId,
          message: plainText,
          status: 'Delivered (Telegram Bot API)',
          delivered: true,
          timestamp: nowIso,
        );
        await _persistLog(log);
        return TelegramDispatchResult(
          success: true,
          delivered: true,
          configured: true,
          message: 'ដំណឹងត្រូវបានបញ្ជូនទៅ Telegram របស់ម្ចាស់ហាងរួចរាល់!',
          log: log,
        );
      }

      final desc = data['description']?.toString() ??
          'HTTP ${response.statusCode ?? 'Error'}';
      final log = TelegramLogEntry(
        id: logId,
        orderId: orderId,
        eventType: eventType,
        chatId: config.chatId,
        message: plainText,
        status: 'Failed ($desc)',
        delivered: false,
        timestamp: nowIso,
      );
      await _persistLog(log);
      return TelegramDispatchResult(
        success: false,
        delivered: false,
        configured: true,
        message: 'Telegram API Error: $desc',
        log: log,
      );
    } catch (e) {
      final errMsg = e.toString().replaceFirst('Exception: ', '');
      final log = TelegramLogEntry(
        id: logId,
        orderId: orderId,
        eventType: eventType,
        chatId: config.chatId,
        message: plainText,
        status: 'Failed ($errMsg)',
        delivered: false,
        timestamp: nowIso,
      );
      await _persistLog(log);
      return TelegramDispatchResult(
        success: false,
        delivered: false,
        configured: true,
        message: 'មិនអាចភ្ជាប់ទៅ Telegram API បានទេ: $errMsg',
        log: log,
      );
    }
  }

  List<TelegramLogEntry> _readLocalLogs() {
    final raw = prefs?.getString(_logsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => TelegramLogEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _saveLocalLogs(List<TelegramLogEntry> logs) async {
    final encoded = jsonEncode(logs.take(100).map((e) => e.toJson()).toList());
    await prefs?.setString(_logsKey, encoded);
  }

  Future<void> _persistLog(TelegramLogEntry log) async {
    final current = _readLocalLogs();
    await _saveLocalLogs([log, ...current]);

    // Best-effort sync to Cloud Firestore telegram_logs
    try {
      await _dio.post(
        '${AppConfig.firestoreBaseUrl}/telegram_logs',
        data: {
          'fields': {
            'orderId': {'stringValue': log.orderId},
            'eventType': {'stringValue': log.eventType},
            'chatId': {'stringValue': log.chatId},
            'message': {'stringValue': log.message},
            'status': {'stringValue': log.status},
            'delivered': {'booleanValue': log.delivered},
            'timestamp': {'stringValue': log.timestamp},
          },
        },
      );
    } catch (_) {}
  }

  Future<List<TelegramLogEntry>> fetchLogs() async {
    final byId = <String, TelegramLogEntry>{};
    for (final local in _readLocalLogs()) {
      byId[local.id] = local;
    }

    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${AppConfig.firestoreBaseUrl}/telegram_logs?pageSize=50',
      );
      final docs = res.data?['documents'];
      if (docs is List) {
        for (final rawDoc in docs) {
          if (rawDoc is! Map) continue;
          final name = (rawDoc['name'] ?? '').toString();
          final docId = name.split('/').last;
          final fields = rawDoc['fields'];
          if (fields is! Map) continue;
          final map = Map<String, dynamic>.from(fields);
          final deliveredVal = map['delivered'];
          final statusStr = _readFirestoreString(map, 'status');
          final deliveredBool = deliveredVal is Map && deliveredVal['booleanValue'] is bool
              ? deliveredVal['booleanValue'] as bool
              : statusStr.toLowerCase().contains('delivered');
          final entry = TelegramLogEntry(
            id: docId,
            orderId: _readFirestoreString(map, 'orderId'),
            eventType: _readFirestoreString(map, 'eventType'),
            chatId: _readFirestoreString(map, 'chatId').isNotEmpty
                ? _readFirestoreString(map, 'chatId')
                : _readFirestoreString(map, 'recipient'),
            message: _readFirestoreString(map, 'message'),
            status: statusStr,
            delivered: deliveredBool,
            timestamp: _readFirestoreString(map, 'timestamp').isNotEmpty
                ? _readFirestoreString(map, 'timestamp')
                : _readFirestoreString(map, 'createdAt'),
          );
          if (docId.isNotEmpty) {
            byId[docId] = entry;
          }
        }
      }
    } catch (_) {}

    final list = byId.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  Future<void> deleteLog(String id) async {
    final current = _readLocalLogs().where((e) => e.id != id).toList();
    await _saveLocalLogs(current);
    try {
      await _dio.delete('${AppConfig.firestoreBaseUrl}/telegram_logs/$id');
    } catch (_) {}
  }

  Future<void> clearLogs() async {
    await prefs?.remove(_logsKey);
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${AppConfig.firestoreBaseUrl}/telegram_logs?pageSize=100',
      );
      final docs = res.data?['documents'];
      if (docs is List) {
        await Future.wait(
          docs.whereType<Map>().map((doc) {
            final name = (doc['name'] ?? '').toString();
            final docId = name.split('/').last;
            if (docId.isEmpty) return Future.value();
            return _dio
                .delete('${AppConfig.firestoreBaseUrl}/telegram_logs/$docId')
                .catchError((_) => Response(requestOptions: RequestOptions()));
          }),
        );
      }
    } catch (_) {}
  }
}
