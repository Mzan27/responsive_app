import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/product_card.dart';
import '../../core/widgets/size_guide_sheet.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final String productId;
  final ProductModel? initialProduct;

  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int? _selectedSize;
  String? _selectedColor;
  int _selectedImageIdx = 0;

  final _reviewNameCtrl = TextEditingController();
  final _reviewCommentCtrl = TextEditingController();
  int _reviewRating = 5;

  @override
  void dispose() {
    _reviewNameCtrl.dispose();
    _reviewCommentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final products = ref.watch(productsProvider).asData?.value ?? [];
    final product = widget.initialProduct ??
        products.firstWhere(
          (p) => p.id == widget.productId,
          orElse: () => products.first,
        );

    final size = _selectedSize ??
        (product.sizes.isNotEmpty ? product.sizes.first : 40);
    final color = _selectedColor ??
        (product.colors.isNotEmpty ? product.colors.first : 'Standard');
    final gallery = product.imagesForColor(color);
    final safeIdx = _selectedImageIdx < gallery.length ? _selectedImageIdx : 0;

    final isWishlisted =
        ref.watch(wishlistProvider).any((p) => p.id == product.id);
    final allReviews = ref.watch(reviewsProvider);
    final productReviews =
        allReviews.where((r) => r.productId == product.id).toList();
    final related = products
        .where((p) => p.id != product.id && p.category == product.category)
        .take(4)
        .toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(product.brand),
        actions: [
          IconButton(
            icon: Icon(
              isWishlisted ? Icons.favorite : Icons.favorite_border,
              color: isWishlisted ? AppColors.primary : null,
            ),
            onPressed: () =>
                ref.read(wishlistProvider.notifier).toggle(product),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          // Image Gallery (Tap to Zoom)
          GestureDetector(
            onTap: () {
              showDialog(
                context: context,
                builder: (_) => Dialog.fullscreen(
                  backgroundColor: Colors.black.withValues(alpha: 0.94),
                  child: Stack(
                    children: [
                      Center(
                        child: InteractiveViewer(
                          minScale: 1.0,
                          maxScale: 4.0,
                          child: AppProductImage(
                            imagePath: gallery[safeIdx],
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 16,
                        right: 16,
                        child: IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white12,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: Stack(
              children: [
                Container(
                  height: 280,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF151E32)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Hero(
                    tag: 'shoe-${product.id}',
                    child: AppProductImage(
                      imagePath: gallery[safeIdx],
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.zoom_in_rounded,
                            size: 15, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          s.t('ពង្រីក', 'Zoom'),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (gallery.length > 1) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 60,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: gallery.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => setState(() => _selectedImageIdx = i),
                  child: Container(
                    width: 60,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: i == safeIdx
                            ? AppColors.primary
                            : Colors.grey.withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: AppProductImage(imagePath: gallery[i]),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),

          // Title, Rating, Stock
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  product.brand.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (product.stock > 0 ? AppColors.green : AppColors.danger)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  product.stock > 0
                      ? s.t('មានក្នុងស្តុក (${product.stock})',
                          'In Stock (${product.stock})')
                      : s.t('អស់ស្តុក', 'Out of Stock'),
                  style: TextStyle(
                    color:
                        product.stock > 0 ? AppColors.green : AppColors.danger,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(Icons.star_rounded, color: AppColors.gold, size: 18),
              const SizedBox(width: 3),
              Text(
                '${product.rating.toStringAsFixed(1)} (${product.reviewCount})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            s.isKm ? product.khmerName : product.name,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            s.isKm
                ? 'ម៉ាក ${product.brand} • ${product.category}'
                : '${product.brand} • ${product.category.toUpperCase()}',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '\$${product.price.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
              if (product.originalPrice > product.price) ...[
                const SizedBox(width: 10),
                Text(
                  '\$${product.originalPrice.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 16,
                    decoration: TextDecoration.lineThrough,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.5),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),

          // Color Selector
          Text(
            s.t('ជ្រើសរើសពណ៌៖ $color', 'Select Color: $color'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: product.colors
                .map(
                  (c) => ChoiceChip(
                    label: Text(c),
                    selected: color == c,
                    onSelected: (_) => setState(() {
                      _selectedColor = c;
                      _selectedImageIdx = 0;
                    }),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 18),

          // EU Size Selector + Size Guide
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.t('ជ្រើសរើសទំហំ (EU Size)', 'Select Size (EU)'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextButton.icon(
                onPressed: () => SizeGuideSheet.show(context),
                icon: const Icon(Icons.straighten_rounded, size: 18),
                label: Text(s.t('តារាងវាស់ទំហំ', 'Size Guide')),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: product.sizes
                .map(
                  (eu) => ChoiceChip(
                    label: Text('EU $eu',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    selected: size == eu,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: size == eu ? Colors.white : null,
                    ),
                    onSelected: (_) => setState(() => _selectedSize = eu),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),

          // Description & Specs
          Text(
            s.t('ព័ត៌មានលម្អិត', 'Product Details'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(product.description, style: const TextStyle(height: 1.5)),
          const SizedBox(height: 10),
          if (product.material.isNotEmpty)
            Text(
              '• ${s.t('សម្ភារៈ', 'Material')}: ${product.material}\n• ${s.t('ភេទ', 'Gender')}: ${product.gender}',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.75),
              ),
            ),
          const Divider(height: 36),

          // Reviews Section
          Text(
            s.t('ការវាយតម្លៃពីអតិថិជន (${productReviews.length})',
                'Customer Reviews (${productReviews.length})'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          ...productReviews.map(
            (r) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(r.customerName,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Row(
                          children: List.generate(
                            r.rating,
                            (_) => const Icon(Icons.star_rounded,
                                size: 15, color: AppColors.gold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(r.comment),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Submit Review Form
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('សរសេរការវាយតម្លៃរបស់អ្នក', 'Write a Review'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(
                      5,
                      (i) => IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          i < _reviewRating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: AppColors.gold,
                          size: 28,
                        ),
                        onPressed: () =>
                            setState(() => _reviewRating = i + 1),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reviewNameCtrl,
                    decoration: InputDecoration(
                      hintText: s.t('ឈ្មោះរបស់អ្នក', 'Your Name'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reviewCommentCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText:
                          s.t('មតិយោបល់របស់អ្នក...', 'Share your thoughts...'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () async {
                      if (_reviewCommentCtrl.text.trim().isEmpty) return;
                      await ref.read(reviewsProvider.notifier).submit(
                            productId: product.id,
                            customerName: _reviewNameCtrl.text.trim().isEmpty
                                ? 'StepUp Customer'
                                : _reviewNameCtrl.text.trim(),
                            rating: _reviewRating,
                            comment: _reviewCommentCtrl.text.trim(),
                          );
                      _reviewCommentCtrl.clear();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(s.t('អរគុណសម្រាប់ការវាយតម្លៃ!',
                                'Thank you for your review!')),
                          ),
                        );
                      }
                    },
                    child: Text(s.t('បញ្ជូនការវាយតម្លៃ', 'Submit Review')),
                  ),
                ],
              ),
            ),
          ),

          // Related Shoes
          if (related.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              s.t('ស្បែកជើងដែលប្រហាក់ប្រហែល', 'Related Shoes'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: related.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 280,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 350,
              ),
              itemBuilder: (_, idx) => ProductCard(product: related[idx]),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    ref.read(cartProvider.notifier).addItem(
                          product,
                          size: size,
                          color: color,
                        );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          s.t('បានបន្ថែម Size $size ចូលកន្ត្រក!',
                              'Added Size $size to cart!'),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: Text(s.t('ចូលកន្ត្រក', 'Add to Cart')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    ref.read(cartProvider.notifier).addItem(
                          product,
                          size: size,
                          color: color,
                        );
                    context.push('/checkout');
                  },
                  icon: const Icon(Icons.flash_on_rounded, size: 18),
                  label: Text(s.t('ទិញភ្លាមៗ', 'Buy Now')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
