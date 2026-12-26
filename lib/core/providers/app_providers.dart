import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../network/api_service.dart';

// API Service Provider
final apiServiceProvider = Provider<ApiService>((ref) {
  final prefs = ref.watch(sharedPrefsProvider);
  return ApiService(prefs: prefs);
});

// SharedPreferences Provider (overridden in main)
final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences not initialized');
});

// Theme Mode Provider
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'stepup_theme';

  @override
  ThemeMode build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final saved = prefs.getString(_key) ?? 'dark';
    return saved == 'light' ? ThemeMode.light : ThemeMode.dark;
  }

  void toggle() {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    ref
        .read(sharedPrefsProvider)
        .setString(_key, next == ThemeMode.light ? 'light' : 'dark');
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

// Language Provider ('km' | 'en')
class LangNotifier extends Notifier<String> {
  static const _key = 'stepup_lang';

  @override
  String build() {
    return ref.watch(sharedPrefsProvider).getString(_key) ?? 'km';
  }

  void toggle() {
    final next = state == 'km' ? 'en' : 'km';
    state = next;
    ref.read(sharedPrefsProvider).setString(_key, next);
  }
}

final langProvider = NotifierProvider<LangNotifier, String>(LangNotifier.new);

final stringsProvider = Provider<AppStrings>((ref) {
  return AppStrings(ref.watch(langProvider));
});

// Auth Provider
class AuthNotifier extends Notifier<AppUser?> {
  static const _userKey = 'stepup_user';
  static const _tokenKey = 'stepup_token';

  @override
  AppUser? build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final token = prefs.getString(_tokenKey);
    if (token != null && token.isNotEmpty) {
      ref.read(apiServiceProvider).setAuthToken(token);
    }
    final raw = prefs.getString(_userKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        return AppUser.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
      } catch (_) {}
    }
    return null;
  }

  Future<AppUser> login(String email, String password) async {
    final result = await ref.read(apiServiceProvider).login(email, password);
    state = result.user;
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setString(_tokenKey, result.token);
    await prefs.setString(_userKey, jsonEncode(result.user.toJson()));
    return result.user;
  }

  Future<AppUser> register(String name, String email, String password) async {
    final result =
        await ref.read(apiServiceProvider).register(name, email, password);
    state = result.user;
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setString(_tokenKey, result.token);
    await prefs.setString(_userKey, jsonEncode(result.user.toJson()));
    return result.user;
  }

  Future<void> logout() async {
    state = null;
    ref.read(apiServiceProvider).setAuthToken(null);
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AppUser?>(AuthNotifier.new);

// Catalog Providers
final productsProvider = FutureProvider<List<ProductModel>>((ref) async {
  return ref.read(apiServiceProvider).fetchProducts();
});

final categoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  return ref.read(apiServiceProvider).fetchCategories();
});

final brandsProvider = FutureProvider<List<BrandModel>>((ref) async {
  return ref.read(apiServiceProvider).fetchBrands();
});

// Reviews Provider (Stateful so newly submitted reviews appear immediately)
class ReviewsNotifier extends Notifier<List<ReviewModel>> {
  @override
  List<ReviewModel> build() {
    _load();
    return [];
  }

  Future<void> _load() async {
    final data = await ref.read(apiServiceProvider).fetchReviews();
    state = data;
  }

  Future<void> submit({
    required String productId,
    required String customerName,
    required int rating,
    required String comment,
  }) async {
    final created = await ref.read(apiServiceProvider).submitReview(
          productId: productId,
          customerName: customerName,
          rating: rating,
          comment: comment,
        );
    state = [created, ...state];
  }
}

final reviewsProvider =
    NotifierProvider<ReviewsNotifier, List<ReviewModel>>(ReviewsNotifier.new);

// Cart State & Notifier
class CartState {
  final List<CartItemModel> items;
  final AppliedCouponModel? coupon;

  const CartState({this.items = const [], this.coupon});

  int get totalItemsCount => items.fold(0, (sum, i) => sum + i.quantity);

  double get subtotal =>
      items.fold(0.0, (sum, i) => sum + (i.price * i.quantity));

  double shippingFeeFor({bool isPhnomPenh = true}) {
    if (items.isEmpty) return 0;
    if (subtotal >= AppConfig.freeShippingThreshold) return 0;
    if (coupon?.type == 'shipping') return 0;
    return isPhnomPenh
        ? AppConfig.defaultShippingFeePP
        : AppConfig.defaultShippingFeeProvince;
  }

  double get discountAmount {
    if (coupon == null) return 0;
    if (coupon!.type == 'shipping') return 0;
    return coupon!.discountAmount.clamp(0, subtotal);
  }

  double grandTotalFor({bool isPhnomPenh = true}) {
    final fee = shippingFeeFor(isPhnomPenh: isPhnomPenh);
    return (subtotal - discountAmount + fee).clamp(0, double.infinity);
  }

  CartState copyWith({
    List<CartItemModel>? items,
    AppliedCouponModel? coupon,
    bool clearCoupon = false,
  }) =>
      CartState(
        items: items ?? this.items,
        coupon: clearCoupon ? null : (coupon ?? this.coupon),
      );
}

class CartNotifier extends Notifier<CartState> {
  static const _key = 'stepup_cart';

  @override
  CartState build() {
    final raw = ref.watch(sharedPrefsProvider).getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        final items = decoded
            .map((e) => CartItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        return CartState(items: items);
      } catch (_) {}
    }
    return const CartState();
  }

  void _persist(List<CartItemModel> items) {
    ref
        .read(sharedPrefsProvider)
        .setString(_key, jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  void addItem(ProductModel product, {int? size, String? color, int qty = 1}) {
    final selectedSize =
        size ?? (product.sizes.isNotEmpty ? product.sizes.first : 40);
    final selectedColor =
        color ?? (product.colors.isNotEmpty ? product.colors.first : 'Standard');

    final list = [...state.items];
    final idx = list.indexWhere((i) =>
        i.productId == product.id &&
        i.size == selectedSize &&
        i.color == selectedColor);

    if (idx != -1) {
      list[idx] = list[idx].copyWith(quantity: list[idx].quantity + qty);
    } else {
      list.add(
        CartItemModel(
          cartItemId:
              '${product.id}-$selectedSize-$selectedColor-${DateTime.now().millisecondsSinceEpoch}',
          productId: product.id,
          name: product.name,
          khmerName: product.khmerName,
          brand: product.brand,
          price: product.price,
          originalPrice: product.originalPrice,
          image: product.primaryImage,
          size: selectedSize,
          color: selectedColor,
          quantity: qty,
          availableSizes: product.sizes,
        ),
      );
    }
    state = state.copyWith(items: list);
    _persist(list);
  }

  void updateQuantity(String cartItemId, int newQty) {
    if (newQty <= 0) {
      removeItem(cartItemId);
      return;
    }
    final list = state.items
        .map((i) => i.cartItemId == cartItemId ? i.copyWith(quantity: newQty) : i)
        .toList();
    state = state.copyWith(items: list);
    _persist(list);
  }

  void updateSize(String cartItemId, int newSize) {
    final list = state.items
        .map((i) => i.cartItemId == cartItemId ? i.copyWith(size: newSize) : i)
        .toList();
    state = state.copyWith(items: list);
    _persist(list);
  }

  void removeItem(String cartItemId) {
    final list = state.items.where((i) => i.cartItemId != cartItemId).toList();
    state = state.copyWith(items: list);
    _persist(list);
  }

  void applyCoupon(AppliedCouponModel coupon) {
    state = state.copyWith(coupon: coupon);
  }

  void removeCoupon() {
    state = state.copyWith(clearCoupon: true);
  }

  void clear() {
    state = const CartState();
    _persist([]);
  }
}

final cartProvider = NotifierProvider<CartNotifier, CartState>(CartNotifier.new);

// Wishlist Provider
class WishlistNotifier extends Notifier<List<ProductModel>> {
  static const _key = 'stepup_wishlist';

  @override
  List<ProductModel> build() {
    final raw = ref.watch(sharedPrefsProvider).getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        return decoded
            .map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }
    return [];
  }

  void toggle(ProductModel product) {
    final exists = state.any((p) => p.id == product.id);
    final next = exists
        ? state.where((p) => p.id != product.id).toList()
        : [...state, product];
    state = next;
    ref
        .read(sharedPrefsProvider)
        .setString(_key, jsonEncode(next.map((e) => e.toJson()).toList()));
  }

  bool contains(String productId) => state.any((p) => p.id == productId);
}

final wishlistProvider =
    NotifierProvider<WishlistNotifier, List<ProductModel>>(
        WishlistNotifier.new);

// Last Placed Order Provider (for Order Confirmation)
class LastOrderNotifier extends Notifier<OrderModel?> {
  @override
  OrderModel? build() => null;
  void setOrder(OrderModel? order) => state = order;
}

final lastOrderProvider =
    NotifierProvider<LastOrderNotifier, OrderModel?>(LastOrderNotifier.new);

// Selected Category Filter from Home -> Shop
class ShopCategoryFilterNotifier extends Notifier<String> {
  @override
  String build() => 'all';
  void select(String categoryId) => state = categoryId;
}

final shopCategoryFilterProvider =
    NotifierProvider<ShopCategoryFilterNotifier, String>(
        ShopCategoryFilterNotifier.new);
