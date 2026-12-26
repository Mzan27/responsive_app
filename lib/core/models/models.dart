class CategoryModel {
  final String id;
  final String name;
  final String khmerName;
  final String icon;
  final String description;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.khmerName,
    required this.icon,
    required this.description,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) => CategoryModel(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        khmerName: (json['khmerName'] ?? json['khmer_name'] ?? json['name'] ?? '')
            .toString(),
        icon: json['icon']?.toString() ?? 'footprints',
        description: json['description']?.toString() ?? '',
      );
}

class BrandModel {
  final String id;
  final String name;
  final String logo;

  const BrandModel({required this.id, required this.name, required this.logo});

  factory BrandModel.fromJson(Map<String, dynamic> json) => BrandModel(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        logo: json['logo']?.toString() ?? '',
      );
}

class ProductModel {
  final String id;
  final String name;
  final String khmerName;
  final String brand;
  final String category;
  final double price;
  final double originalPrice;
  final int discountPercent;
  final double rating;
  final int reviewCount;
  final int stock;
  final bool isFeatured;
  final bool isNewArrival;
  final String badge;
  final List<int> sizes;
  final List<String> colors;
  final String material;
  final String gender;
  final String description;
  final List<String> images;
  final Map<String, List<String>> colorImages;

  const ProductModel({
    required this.id,
    required this.name,
    required this.khmerName,
    required this.brand,
    required this.category,
    required this.price,
    required this.originalPrice,
    required this.discountPercent,
    required this.rating,
    required this.reviewCount,
    required this.stock,
    required this.isFeatured,
    required this.isNewArrival,
    required this.badge,
    required this.sizes,
    required this.colors,
    required this.material,
    required this.gender,
    required this.description,
    required this.images,
    this.colorImages = const {},
  });

  List<String> imagesForColor(String? color) {
    if (color != null &&
        colorImages.containsKey(color) &&
        colorImages[color]!.isNotEmpty) {
      return colorImages[color]!;
    }
    return images;
  }

  String get primaryImage =>
      images.isNotEmpty ? images.first : './products/nike-air-vapormax.png';

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawSizes = json['sizes'];
    final sizes = rawSizes is List
        ? rawSizes.map((e) => int.tryParse(e.toString()) ?? 40).toList()
        : [39, 40, 41, 42, 43];

    final rawColors = json['colors'];
    final colors = rawColors is List
        ? rawColors.map((e) => e.toString()).toList()
        : ['Black'];

    final rawImages = json['images'];
    final images = rawImages is List
        ? rawImages.map((e) => e.toString()).toList()
        : ['./products/nike-air-vapormax.png'];

    final rawColorImages = json['colorImages'];
    final Map<String, List<String>> colorImages = {};
    if (rawColorImages is Map) {
      rawColorImages.forEach((k, v) {
        if (v is List) {
          colorImages[k.toString()] = v.map((e) => e.toString()).toList();
        }
      });
    }

    final price = double.tryParse((json['price'] ?? 0).toString()) ?? 0.0;
    final originalPrice = double.tryParse(
          (json['originalPrice'] ?? json['original_price'] ?? price).toString(),
        ) ??
        price;

    return ProductModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      khmerName:
          (json['khmerName'] ?? json['khmer_name'] ?? json['name'] ?? '')
              .toString(),
      brand: json['brand']?.toString() ?? '',
      category: json['category']?.toString() ?? 'sneakers',
      price: price,
      originalPrice: originalPrice,
      discountPercent: int.tryParse(
            (json['discountPercent'] ?? json['discount_percent'] ?? 0)
                .toString(),
          ) ??
          0,
      rating: double.tryParse((json['rating'] ?? 4.8).toString()) ?? 4.8,
      reviewCount: int.tryParse(
            (json['reviewCount'] ?? json['review_count'] ?? 0).toString(),
          ) ??
          0,
      stock: int.tryParse((json['stock'] ?? 0).toString()) ?? 0,
      isFeatured: json['isFeatured'] == true ||
          json['is_featured'] == true ||
          json['is_featured'] == 1,
      isNewArrival: json['isNewArrival'] == true ||
          json['is_new_arrival'] == true ||
          json['is_new_arrival'] == 1,
      badge: json['badge']?.toString() ?? '',
      sizes: sizes,
      colors: colors,
      material: json['material']?.toString() ?? '',
      gender: json['gender']?.toString() ?? 'Unisex',
      description: json['description']?.toString() ?? '',
      images: images,
      colorImages: colorImages,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'khmerName': khmerName,
        'brand': brand,
        'category': category,
        'price': price,
        'originalPrice': originalPrice,
        'discountPercent': discountPercent,
        'rating': rating,
        'reviewCount': reviewCount,
        'stock': stock,
        'isFeatured': isFeatured,
        'isNewArrival': isNewArrival,
        'badge': badge,
        'sizes': sizes,
        'colors': colors,
        'material': material,
        'gender': gender,
        'description': description,
        'images': images,
        'colorImages': colorImages,
      };
}

class CartItemModel {
  final String cartItemId;
  final String productId;
  final String name;
  final String khmerName;
  final String brand;
  final double price;
  final double originalPrice;
  final String image;
  final int size;
  final String color;
  final int quantity;
  final List<int> availableSizes;

  const CartItemModel({
    required this.cartItemId,
    required this.productId,
    required this.name,
    required this.khmerName,
    required this.brand,
    required this.price,
    required this.originalPrice,
    required this.image,
    required this.size,
    required this.color,
    required this.quantity,
    this.availableSizes = const [38, 39, 40, 41, 42, 43, 44, 45],
  });

  CartItemModel copyWith({int? size, int? quantity}) => CartItemModel(
        cartItemId: cartItemId,
        productId: productId,
        name: name,
        khmerName: khmerName,
        brand: brand,
        price: price,
        originalPrice: originalPrice,
        image: image,
        size: size ?? this.size,
        color: color,
        quantity: quantity ?? this.quantity,
        availableSizes: availableSizes,
      );

  factory CartItemModel.fromJson(Map<String, dynamic> json) => CartItemModel(
        cartItemId: json['cartItemId']?.toString() ?? '',
        productId: json['productId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        khmerName: json['khmerName']?.toString() ?? '',
        brand: json['brand']?.toString() ?? '',
        price: double.tryParse(json['price'].toString()) ?? 0,
        originalPrice: double.tryParse(json['originalPrice'].toString()) ?? 0,
        image: json['image']?.toString() ?? '',
        size: int.tryParse(json['size'].toString()) ?? 40,
        color: json['color']?.toString() ?? 'Standard',
        quantity: int.tryParse(json['quantity'].toString()) ?? 1,
        availableSizes: (json['availableSizes'] is List)
            ? (json['availableSizes'] as List)
                .map((e) => int.tryParse(e.toString()) ?? 40)
                .toList()
            : const [38, 39, 40, 41, 42, 43, 44, 45],
      );

  Map<String, dynamic> toJson() => {
        'cartItemId': cartItemId,
        'productId': productId,
        'name': name,
        'khmerName': khmerName,
        'brand': brand,
        'price': price,
        'originalPrice': originalPrice,
        'image': image,
        'size': size,
        'color': color,
        'quantity': quantity,
        'availableSizes': availableSizes,
      };
}

class AppliedCouponModel {
  final String code;
  final double discountAmount;
  final String type;
  final String description;

  const AppliedCouponModel({
    required this.code,
    required this.discountAmount,
    required this.type,
    required this.description,
  });

  factory AppliedCouponModel.fromJson(Map<String, dynamic> json) =>
      AppliedCouponModel(
        code: json['code']?.toString() ?? '',
        discountAmount: double.tryParse(
              (json['discountAmount'] ?? json['discount'] ?? 0).toString(),
            ) ??
            0,
        type: (json['type'] ?? json['discountType'] ?? 'fixed').toString(),
        description: json['description']?.toString() ?? '',
      );
}

class ReviewModel {
  final String id;
  final String productId;
  final String customerName;
  final int rating;
  final String comment;
  final String date;

  const ReviewModel({
    required this.id,
    required this.productId,
    required this.customerName,
    required this.rating,
    required this.comment,
    required this.date,
  });

  factory ReviewModel.fromJson(Map<String, dynamic> json) => ReviewModel(
        id: json['id']?.toString() ?? '',
        productId: json['productId']?.toString() ?? '',
        customerName: json['customerName']?.toString() ?? 'Anonymous',
        rating: int.tryParse((json['rating'] ?? 5).toString()) ?? 5,
        comment: json['comment']?.toString() ?? '',
        date: json['date']?.toString() ?? '',
      );
}

class OrderTimelineEvent {
  final String status;
  final String timestamp;
  final String note;

  const OrderTimelineEvent({
    required this.status,
    required this.timestamp,
    required this.note,
  });

  factory OrderTimelineEvent.fromJson(Map<String, dynamic> json) {
    final date = (json['date'] ?? '').toString().trim();
    final time = (json['time'] ?? '').toString().trim();
    final combined = [date, time].where((e) => e.isNotEmpty).join(' ');
    final ts = (json['timestamp'] ??
            (combined.isNotEmpty ? combined : ''))
        .toString();

    return OrderTimelineEvent(
      status: (json['status'] ?? '').toString(),
      timestamp: ts,
      note: (json['note'] ?? json['label'] ?? json['description'] ?? '')
          .toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'status': status,
        'timestamp': timestamp,
        'note': note,
      };
}

class OrderModel {
  final String id;
  final String docId;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final Map<String, dynamic> shippingAddress;
  final List<Map<String, dynamic>> items;
  final double subtotal;
  final double discountAmount;
  final String? couponCode;
  final double shippingFee;
  final double totalAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String orderStatus;
  final String? trackingNumber;
  final bool telegramNotified;
  final List<OrderTimelineEvent> timeline;
  final String createdAt;

  const OrderModel({
    required this.id,
    this.docId = '',
    required this.customerName,
    required this.customerPhone,
    required this.customerEmail,
    required this.shippingAddress,
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    this.couponCode,
    required this.shippingFee,
    required this.totalAmount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.orderStatus,
    this.trackingNumber,
    required this.telegramNotified,
    required this.timeline,
    required this.createdAt,
  });

  OrderModel copyWith({
    String? docId,
    String? paymentStatus,
    String? orderStatus,
    String? trackingNumber,
    bool? telegramNotified,
    List<OrderTimelineEvent>? timeline,
  }) =>
      OrderModel(
        id: id,
        docId: docId ?? this.docId,
        customerName: customerName,
        customerPhone: customerPhone,
        customerEmail: customerEmail,
        shippingAddress: shippingAddress,
        items: items,
        subtotal: subtotal,
        discountAmount: discountAmount,
        couponCode: couponCode,
        shippingFee: shippingFee,
        totalAmount: totalAmount,
        paymentMethod: paymentMethod,
        paymentStatus: paymentStatus ?? this.paymentStatus,
        orderStatus: orderStatus ?? this.orderStatus,
        trackingNumber: trackingNumber ?? this.trackingNumber,
        telegramNotified: telegramNotified ?? this.telegramNotified,
        timeline: timeline ?? this.timeline,
        createdAt: createdAt,
      );

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    final rawTimeline = json['timeline'] ?? json['statusTimeline'];
    final timeline = rawTimeline is List
        ? rawTimeline
            .whereType<Map>()
            .map((e) => OrderTimelineEvent.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <OrderTimelineEvent>[];

    final rawId = (json['orderNumber'] ?? json['orderId'] ?? json['id'] ?? '')
        .toString()
        .replaceFirst('#', '');
    final docId = (json['docId'] ?? json['id'] ?? rawId).toString();
    final rawStatus =
        (json['orderStatus'] ?? json['status'] ?? 'Confirmed').toString();
    final normalizedStatus = rawStatus.isEmpty
        ? 'Confirmed'
        : '${rawStatus[0].toUpperCase()}${rawStatus.substring(1)}';

    final shippingMap = json['shippingAddress'] is Map
        ? Map<String, dynamic>.from(json['shippingAddress'] as Map)
        : <String, dynamic>{
            if (json['province'] != null) 'province': json['province'],
            if (json['district'] != null) 'district': json['district'],
            if (json['streetAddress'] != null)
              'streetAddress': json['streetAddress'],
          };

    return OrderModel(
      id: rawId.isNotEmpty ? rawId : docId,
      docId: docId,
      customerName: (json['customerName'] ?? '').toString(),
      customerPhone: (json['customerPhone'] ?? '').toString(),
      customerEmail: (json['customerEmail'] ?? '').toString(),
      shippingAddress: shippingMap,
      items: items,
      subtotal: double.tryParse((json['subtotal'] ?? 0).toString()) ?? 0,
      discountAmount:
          double.tryParse((json['discountAmount'] ?? 0).toString()) ?? 0,
      couponCode: json['couponCode']?.toString(),
      shippingFee: double.tryParse((json['shippingFee'] ?? 0).toString()) ?? 0,
      totalAmount: double.tryParse(
              (json['totalAmount'] ?? json['grandTotal'] ?? 0).toString()) ??
          0,
      paymentMethod: (json['paymentMethod'] ?? 'COD').toString(),
      paymentStatus: (json['paymentStatus'] ?? 'Pending').toString(),
      orderStatus: normalizedStatus,
      trackingNumber: json['trackingNumber']?.toString(),
      telegramNotified: json['telegramNotified'] == true,
      timeline: timeline,
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'docId': docId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerEmail': customerEmail,
        'shippingAddress': shippingAddress,
        'items': items,
        'subtotal': subtotal,
        'discountAmount': discountAmount,
        'couponCode': couponCode,
        'shippingFee': shippingFee,
        'totalAmount': totalAmount,
        'paymentMethod': paymentMethod,
        'paymentStatus': paymentStatus,
        'orderStatus': orderStatus,
        'trackingNumber': trackingNumber,
        'telegramNotified': telegramNotified,
        'timeline': timeline.map((e) => e.toJson()).toList(),
        'createdAt': createdAt,
      };
}

class AppUser {
  final String id;
  final String name;
  final String email;
  final String role;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  bool get isAdmin => role.toLowerCase() == 'admin';

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id']?.toString() ?? '',
        name: (json['name'] ?? json['displayName'] ?? '').toString(),
        email: json['email']?.toString() ?? '',
        role: json['role']?.toString() ??
            (json['isAdmin'] == true ? 'admin' : 'customer'),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
      };
}
