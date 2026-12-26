import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/product_card.dart';
import '../../core/widgets/size_guide_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _heroIdx = 0;
  String _activeCategory = 'all';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authProvider);
    final productsAsync = ref.watch(productsProvider);

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(62),
        child: SafeArea(
          bottom: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              border: Border(
                bottom: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
            child: Row(
              children: [
                // Brand Logo (STEPUP STUDIO)
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, Color(0xFFEA580C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.directions_run_rounded,
                      color: Colors.white, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      RichText(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          children: const [
                            TextSpan(text: 'STEPUP '),
                            TextSpan(
                              text: 'STUDIO',
                              style: TextStyle(color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        s.t('ហាងស្បែកជើងទំនើបកម្ពុជា',
                            'Cambodia Modern Footwear'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),

                // KH | EN Segmented Toggle
                GestureDetector(
                  onTap: () => ref.read(langProvider.notifier).toggle(),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _LangPill(label: 'KH', active: s.isKm),
                        _LangPill(label: 'EN', active: !s.isKm),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),

                // Theme Toggle Button
                _HeaderIconBtn(
                  icon: isDark
                      ? Icons.wb_sunny_outlined
                      : Icons.dark_mode_outlined,
                  iconColor: isDark ? AppColors.gold : const Color(0xFF334155),
                  bgColor: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFE2E8F0),
                  onTap: () => ref.read(themeModeProvider.notifier).toggle(),
                ),
                const SizedBox(width: 6),

                // Size Guide Ruler Button
                _HeaderIconBtn(
                  icon: Icons.straighten_rounded,
                  iconColor: AppColors.primary,
                  bgColor: AppColors.primary.withValues(alpha: 0.16),
                  onTap: () => SizeGuideSheet.show(context),
                ),
                const SizedBox(width: 6),

                // Login / User Orange Pill Button
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () =>
                      user == null ? context.push('/auth') : context.go('/profile'),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.person_outline_rounded,
                            size: 14, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          user == null
                              ? s.t('ចូល', 'Login')
                              : user.name.split(' ').first,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(productsProvider);
        },
        child: productsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text(err.toString())),
          data: (products) {
            final featured = products.where((p) => p.isFeatured).toList();
            final heroList = featured.isNotEmpty ? featured : products;
            final hero = heroList[_heroIdx % heroList.length];

            final filtered = _activeCategory == 'all'
                ? products
                : products
                    .where((p) => p.category == _activeCategory)
                    .toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
              children: [
                // 1. Full-Bleed Real-Photo Hero Carousel Card + Trust Bar
                _HeroCarouselCard(
                  product: hero,
                  onPrev: () => setState(() {
                    _heroIdx = (_heroIdx - 1 + heroList.length) % heroList.length;
                  }),
                  onNext: () => setState(() {
                    _heroIdx = (_heroIdx + 1) % heroList.length;
                  }),
                  onShopNow: () =>
                      context.push('/product/${hero.id}', extra: hero),
                ),
                const SizedBox(height: 14),

                // 2. Exclusive Promo Codes Card (STEPUP10 & WELCOME20)
                _PromoCodesBox(),
                const SizedBox(height: 14),

                // 3. Category Filter Pills (All, Sneakers, Formal, Casual, Sandals)
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _CategoryPill(
                        label: s.t('ទាំងអស់', 'All'),
                        active: _activeCategory == 'all',
                        onTap: () => setState(() => _activeCategory = 'all'),
                      ),
                      _CategoryPill(
                        label: s.t('ស្បែកជើងកីឡា', 'Sneakers'),
                        active: _activeCategory == 'sneakers',
                        onTap: () =>
                            setState(() => _activeCategory = 'sneakers'),
                      ),
                      _CategoryPill(
                        label: s.t('ស្បែកជើងធ្វើការ', 'Formal'),
                        active: _activeCategory == 'formal',
                        onTap: () => setState(() => _activeCategory = 'formal'),
                      ),
                      _CategoryPill(
                        label: s.t('ស្បែកជើងស៊ក', 'Casual'),
                        active: _activeCategory == 'casual',
                        onTap: () => setState(() => _activeCategory = 'casual'),
                      ),
                      _CategoryPill(
                        label: s.t('ស្បែកជើងផ្ទាត់', 'Sandals'),
                        active: _activeCategory == 'sandals',
                        onTap: () =>
                            setState(() => _activeCategory = 'sandals'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 4. Trending Shoes Header + 2-Column Real Photo Grid
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      s.t('ស្បែកជើងពេញនិយម', 'Trending Shoes'),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    GestureDetector(
                      onTap: () {
                        ref
                            .read(shopCategoryFilterProvider.notifier)
                            .select(_activeCategory);
                        context.go('/shop');
                      },
                      child: Text(
                        s.t('មើលទាំងអស់ →', 'See All →'),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 230,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 295,
                  ),
                  itemBuilder: (context, idx) =>
                      ProductCard(product: filtered[idx]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LangPill extends StatelessWidget {
  final String label;
  final bool active;
  const _LangPill({required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: active ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: active ? Colors.white : AppColors.darkTextSecondary,
        ),
      ),
    );
  }
}

class _HeaderIconBtn extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final VoidCallback onTap;

  const _HeaderIconBtn({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 16, color: iconColor),
      ),
    );
  }
}

class _HeroCarouselCard extends ConsumerWidget {
  final ProductModel product;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onShopNow;

  const _HeroCarouselCard({
    required this.product,
    required this.onPrev,
    required this.onNext,
    required this.onShopNow,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Top Full-Bleed Real Image Hero
          SizedBox(
            height: 220,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppProductImage(
                  imagePath: product.primaryImage,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
                // Bottom Gradient Overlay for readability
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Color(0x990A0D14),
                        Color(0xF00A0D14),
                      ],
                      stops: [0.3, 0.72, 1.0],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
                // Top-Left Badge
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      s.t('មកដល់ថ្មី ២០២៦ • ដឹកជញ្ជូនឥតគិតថ្លៃ',
                          'NEW ARRIVALS 2026 • FREE DELIVERY'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                // Top-Right Carousel Prev / Next Arrows
                Positioned(
                  top: 10,
                  right: 10,
                  child: Row(
                    children: [
                      _HeroArrowBtn(icon: Icons.chevron_left, onTap: onPrev),
                      const SizedBox(width: 6),
                      _HeroArrowBtn(icon: Icons.chevron_right, onTap: onNext),
                    ],
                  ),
                ),
                // Bottom Product Title, Price & Shop Now Pill
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 14,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              product.brand,
                              style: const TextStyle(
                                color: AppColors.gold,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.isKm ? product.khmerName : product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  '\$${product.price.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (product.originalPrice > product.price) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '\$${product.originalPrice.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Color(0xFF94A3B8),
                                      fontSize: 12.5,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: onShopNow,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: Text(
                          s.t('ទិញឥឡូវ', 'Shop Now'),
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Trust Strip (1,500+ Pairs | 100% Authentic | KHQR)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _TrustItem(
                  icon: Icons.inventory_2_outlined,
                  color: AppColors.primary,
                  label: s.t('១,៥០០+ គូ', '1,500+ Pairs'),
                ),
                _TrustItem(
                  icon: Icons.verified_user_outlined,
                  color: AppColors.green,
                  label: s.t('សុទ្ធ ១០០%', '100% Authentic'),
                ),
                const _TrustItem(
                  icon: Icons.qr_code_2_rounded,
                  color: AppColors.secondary,
                  label: 'KHQR',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroArrowBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _HeroArrowBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }
}

class _TrustItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  const _TrustItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _PromoCodesBox extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.confirmation_number_outlined,
                  size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                s.t('កូដប្រូម៉ូសិនពិសេស', 'Exclusive Promo Codes'),
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PromoMiniCard(
                  code: 'STEPUP10',
                  subtitle: '-10% OFF',
                  accent: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PromoMiniCard(
                  code: 'WELCOME20',
                  subtitle: '-\$20 OFF',
                  accent: AppColors.gold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PromoMiniCard extends ConsumerWidget {
  final String code;
  final String subtitle;
  final Color accent;
  const _PromoMiniCard({
    required this.code,
    required this.subtitle,
    required this.accent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 10),
                ),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  duration: const Duration(seconds: 2),
                  content: Text(s.t(
                      'បានចម្លងកូដ $code រួចរាល់!', 'Copied promo code $code!')),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.t('ចម្លង', 'Copy'),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: accent == AppColors.gold ? Colors.black : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CategoryPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? AppColors.primary
                : (isDark ? AppColors.darkSurface : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active
                  ? AppColors.primary
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
