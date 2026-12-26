import 'package:flutter/foundation.dart';

class AppConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envWebOrigin = String.fromEnvironment('WEB_ORIGIN');
  static const String envTelegramBotToken =
      String.fromEnvironment('TELEGRAM_BOT_TOKEN');
  static const String envTelegramChatId =
      String.fromEnvironment('TELEGRAM_CHAT_ID');

  static const String firebaseProjectId = 'stepup-shoes-store-2bd6b';
  static String get firestoreBaseUrl =>
      'https://firestore.googleapis.com/v1/projects/$firebaseProjectId/databases/(default)/documents';

  /// Live StepUp Shoes Web Store origin (shared image host for Web & Mobile)
  static String get webStoreOrigin => _envWebOrigin.isNotEmpty
      ? _envWebOrigin.replaceFirst(RegExp(r'/+$'), '')
      : 'https://shoes-store-silk.vercel.app';

  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb) return 'http://localhost:8000/api/v1';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://localhost:8000/api/v1';
  }

  static const String storeName = 'StepUp Shoes';
  static const String contactEmail = 'chhoyyeanseou5@gmail.com';
  static const String contactPhone = '+855 12 888 999';
  static const String showroomAddressKm =
      'មហាវិថីសហព័ន្ធរុស្ស៊ី (Russian Federation Blvd), រាជធានីភ្នំពេញ';
  static const String showroomAddressEn =
      'Russian Federation Blvd, Phnom Penh, Cambodia';
  static const double freeShippingThreshold = 50.0;
  static const double defaultShippingFeePP = 1.50;
  static const double defaultShippingFeeProvince = 2.50;

  static const String heroBannerUrl =
      'https://images.unsplash.com/photo-1600185365926-3a2ce3cdb9eb?auto=format&fit=crop&w=1000&q=85';

  static String get khqrImageUrl => '$webStoreOrigin/aba-khqr.jpg';

  /// Maps any legacy local PNG filenames returned by an older DB/Firestore
  /// directly to the real photography URLs shown on https://shoes-store-silk.vercel.app/
  static const Map<String, String> _legacyToRealPhoto = {
    'nike-air-vapormax.png':
        'https://images.unsplash.com/photo-1600185365926-3a2ce3cdb9eb?auto=format&fit=crop&w=1000&q=85',
    'nike_running.png':
        'https://images.unsplash.com/photo-1600185365926-3a2ce3cdb9eb?auto=format&fit=crop&w=1000&q=85',
    'adidas-ultraboost.png':
        'https://images.unsplash.com/photo-1518002171953-a080ee817e1f?auto=format&fit=crop&w=1000&q=85',
    'adidas_ultraboost.png':
        'https://images.unsplash.com/photo-1518002171953-a080ee817e1f?auto=format&fit=crop&w=1000&q=85',
    'oxford-italian-leather.png':
        'https://images.unsplash.com/photo-1614252235316-8c857d38b5f4?auto=format&fit=crop&w=1000&q=85',
    'oxford_leather.png':
        'https://images.unsplash.com/photo-1614252235316-8c857d38b5f4?auto=format&fit=crop&w=1000&q=85',
    'new-balance-574.png':
        'https://images.unsplash.com/photo-1539185441755-769473a23570?auto=format&fit=crop&w=1000&q=85',
    'converse-chuck-70.png':
        'https://images.unsplash.com/photo-1607522370275-f14206abe5d3?auto=format&fit=crop&w=1000&q=85',
    'stepup-cloud-slide.png':
        'https://images.unsplash.com/photo-1603487742131-4160ec999306?auto=format&fit=crop&w=1000&q=85',
    'sandals.png':
        'https://images.unsplash.com/photo-1603487742131-4160ec999306?auto=format&fit=crop&w=1000&q=85',
    'puma-rs-x.png':
        'https://images.unsplash.com/photo-1608231387042-66d1773070a5?auto=format&fit=crop&w=1000&q=85',
    'leather-penny-loafers.png':
        'https://images.unsplash.com/photo-1533867617858-e7b97e060509?auto=format&fit=crop&w=1000&q=85',
  };

  /// Resolves any product image path to the live real-photo HTTPS URL
  static String resolveImageUrl(String? rawPath) {
    if (rawPath == null || rawPath.isEmpty) {
      return heroBannerUrl;
    }
    if (rawPath.startsWith('data:image/') ||
        rawPath.startsWith('http://') ||
        rawPath.startsWith('https://')) {
      return rawPath;
    }
    final cleaned = rawPath
        .replaceFirst('./', '')
        .replaceFirst(RegExp(r'^/'), '')
        .replaceFirst(RegExp(r'^assets/'), '');
    final fileName = cleaned.split('/').last.toLowerCase();
    if (_legacyToRealPhoto.containsKey(fileName)) {
      return _legacyToRealPhoto[fileName]!;
    }
    return '$webStoreOrigin/$cleaned';
  }

  /// Local bundled real-photo fallback when offline
  static String resolveFallbackAsset(String? rawPath) {
    if (rawPath == null || rawPath.isEmpty || isNetworkImage(rawPath)) {
      return 'assets/products/nike-air-vapormax.jpg';
    }
    final cleaned = rawPath
        .replaceFirst('./', '')
        .replaceFirst(RegExp(r'^/'), '')
        .replaceFirst(RegExp(r'^assets/'), '');
    return 'assets/$cleaned';
  }

  static bool isNetworkImage(String path) =>
      path.startsWith('http://') || path.startsWith('https://');
}
