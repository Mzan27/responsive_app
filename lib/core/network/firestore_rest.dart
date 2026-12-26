import 'package:dio/dio.dart';

import '../config/app_config.dart';

/// Lightweight Cloud Firestore REST API client for real-time sync
/// with the shared `stepup-shoes-store-2bd6b` database.
class FirestoreRestClient {
  final Dio _dio;
  String? _idToken;

  FirestoreRestClient({Dio? dio, String? idToken})
      : _idToken = (idToken != null && idToken.isNotEmpty) ? idToken : null,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
              ),
            );

  /// Sets or clears the Firebase Auth ID token attached to Firestore REST calls.
  void setIdToken(String? token) {
    _idToken = (token != null && token.isNotEmpty) ? token : null;
  }

  Options? _authOptions() {
    final token = _idToken;
    if (token == null || token.isEmpty) return null;
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<List<Map<String, dynamic>>> listCollection(
    String collection, {
    int pageSize = 100,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '${AppConfig.firestoreBaseUrl}/$collection?pageSize=$pageSize',
      options: _authOptions(),
    );
    final docs = res.data?['documents'];
    if (docs is! List) return const [];

    final items = <Map<String, dynamic>>[];
    for (final raw in docs) {
      if (raw is! Map) continue;
      final map = decodeDocument(Map<String, dynamic>.from(raw));
      if (map != null) items.add(map);
    }
    return items;
  }

  Future<Map<String, dynamic>?> getDoc(String collection, String docId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${AppConfig.firestoreBaseUrl}/$collection/${Uri.encodeComponent(docId)}',
        options: _authOptions(),
      );
      if (res.data == null) return null;
      return decodeDocument(res.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> setDoc(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '${AppConfig.firestoreBaseUrl}/$collection/${Uri.encodeComponent(docId)}',
      data: {'fields': encodeFields(data)},
      options: _authOptions(),
    );
    return decodeDocument(res.data ?? {}) ?? {'id': docId, ...data};
  }

  Future<Map<String, dynamic>> createDoc(
    String collection,
    Map<String, dynamic> data,
  ) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '${AppConfig.firestoreBaseUrl}/$collection',
      data: {'fields': encodeFields(data)},
      options: _authOptions(),
    );
    return decodeDocument(res.data ?? {}) ?? data;
  }

  Future<Map<String, dynamic>> patchFields(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final query = data.keys
        .map((k) => 'updateMask.fieldPaths=${Uri.encodeQueryComponent(k)}')
        .join('&');
    final res = await _dio.patch<Map<String, dynamic>>(
      '${AppConfig.firestoreBaseUrl}/$collection/${Uri.encodeComponent(docId)}?$query',
      data: {'fields': encodeFields(data)},
      options: _authOptions(),
    );
    return decodeDocument(res.data ?? {}) ?? {'id': docId, ...data};
  }

  Future<void> deleteDoc(String collection, String docId) async {
    await _dio.delete(
      '${AppConfig.firestoreBaseUrl}/$collection/${Uri.encodeComponent(docId)}',
      options: _authOptions(),
    );
  }

  static Map<String, dynamic>? decodeDocument(Map<String, dynamic> rawDoc) {
    final name = (rawDoc['name'] ?? '').toString();
    final docId = name.isNotEmpty ? name.split('/').last : '';
    final rawFields = rawDoc['fields'];
    if (rawFields is! Map) return null;

    final decoded = <String, dynamic>{};
    rawFields.forEach((key, val) {
      decoded[key.toString()] = decodeValue(val);
    });
    if (docId.isNotEmpty) {
      decoded['docId'] = docId;
      decoded.putIfAbsent('id', () => docId);
    }
    return decoded;
  }

  static dynamic decodeValue(dynamic raw) {
    if (raw is! Map) return raw;
    if (raw.containsKey('nullValue')) return null;
    if (raw.containsKey('stringValue')) return raw['stringValue'];
    if (raw.containsKey('booleanValue')) return raw['booleanValue'];
    if (raw.containsKey('integerValue')) {
      return int.tryParse(raw['integerValue'].toString()) ?? 0;
    }
    if (raw.containsKey('doubleValue')) {
      return double.tryParse(raw['doubleValue'].toString()) ?? 0.0;
    }
    if (raw.containsKey('timestampValue')) return raw['timestampValue'];
    if (raw.containsKey('arrayValue')) {
      final arr = raw['arrayValue'];
      final values = arr is Map ? arr['values'] : null;
      if (values is List) {
        return values.map(decodeValue).toList();
      }
      return <dynamic>[];
    }
    if (raw.containsKey('mapValue')) {
      final mapVal = raw['mapValue'];
      final fields = mapVal is Map ? mapVal['fields'] : null;
      if (fields is Map) {
        final out = <String, dynamic>{};
        fields.forEach((k, v) {
          out[k.toString()] = decodeValue(v);
        });
        return out;
      }
      return <String, dynamic>{};
    }
    return null;
  }

  static Map<String, dynamic> encodeFields(Map<String, dynamic> data) {
    final fields = <String, dynamic>{};
    data.forEach((key, value) {
      fields[key] = encodeValue(value);
    });
    return fields;
  }

  static Map<String, dynamic> encodeValue(dynamic value) {
    if (value == null) return {'nullValue': null};
    if (value is bool) return {'booleanValue': value};
    if (value is int) return {'integerValue': value.toString()};
    if (value is double) return {'doubleValue': value};
    if (value is num) return {'doubleValue': value.toDouble()};
    if (value is String) return {'stringValue': value};
    if (value is DateTime) return {'stringValue': value.toIso8601String()};
    if (value is List) {
      return {
        'arrayValue': {
          'values': value.map(encodeValue).toList(),
        },
      };
    }
    if (value is Map) {
      final nested = <String, dynamic>{};
      value.forEach((k, v) {
        nested[k.toString()] = encodeValue(v);
      });
      return {
        'mapValue': {'fields': nested},
      };
    }
    return {'stringValue': value.toString()};
  }
}
