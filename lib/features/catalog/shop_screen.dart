import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/product_card.dart';
import '../../core/widgets/size_guide_sheet.dart';

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  final _searchController = TextEditingController();
  String _search = '';
  String _selectedBrand = 'all';
  int? _selectedSize;
  RangeValues _priceRange = const RangeValues(20, 180);
  String _sortBy = 'popular'; // popular | price_asc | price_desc | newest

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ProductModel> _applyFilters(List<ProductModel> all, String category) {
    final q = _search.trim().toLowerCase();
    var list = all.where((p) {
      if (category == 'sale') {
        if (p.discountPercent <= 0) return false;
      } else if (category != 'all' && p.category != category) {
        return false;
      }
      if (_selectedBrand != 'all' &&
          p.brand.toLowerCase() != _selectedBrand.toLowerCase()) {
        return false;
      }
      if (_selectedSize != null && !p.sizes.contains(_selectedSize)) {
        return false;
      }
      if (p.price < _priceRange.start || p.price > _priceRange.end) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${p.name} ${p.khmerName} ${p.brand} ${p.category}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    switch (_sortBy) {
      case 'price_asc':
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price_desc':
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'newest':
        list.sort((a, b) => (b.isNewArrival ? 1 : 0) - (a.isNewArrival ? 1 : 0));
        break;
      default:
        list.sort((a, b) => b.rating.compareTo(a.rating));
    }
    return list;
  }

  void _openFilterSheet(List<BrandModel> brands) {
    final s = ref.read(stringsProvider);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      s.t('តម្រងស្វែងរក', 'Filter Shoes'),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _selectedBrand = 'all';
                          _selectedSize = null;
                          _priceRange = const RangeValues(20, 180);
                          _sortBy = 'popular';
                        });
                        ref
                            .read(shopCategoryFilterProvider.notifier)
                            .select('all');
                        Navigator.pop(context);
                      },
                      child: Text(s.t('កំណត់ឡើងវិញ', 'Reset')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Brand
                Text(s.t('ម៉ាកស្បែកជើង (Brand)', 'Brand'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(s.t('ទាំងអស់', 'All')),
                      selected: _selectedBrand == 'all',
                      onSelected: (_) {
                        setModalState(() => _selectedBrand = 'all');
                        setState(() {});
                      },
                    ),
                    ...brands.map(
                      (b) => ChoiceChip(
                        label: Text(b.name),
                        selected: _selectedBrand == b.name,
                        onSelected: (_) {
                          setModalState(() => _selectedBrand = b.name);
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // EU Size
                Text(s.t('ទំហំ EU Size (38 - 45)', 'EU Size (38 - 45)'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(s.t('គ្រប់ទំហំ', 'Any')),
                      selected: _selectedSize == null,
                      onSelected: (_) {
                        setModalState(() => _selectedSize = null);
                        setState(() {});
                      },
                    ),
                    for (var eu = 38; eu <= 45; eu++)
                      ChoiceChip(
                        label: Text('$eu'),
                        selected: _selectedSize == eu,
                        onSelected: (_) {
                          setModalState(() => _selectedSize = eu);
                          setState(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Price Range
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(s.t('ចន្លោះតម្លៃ', 'Price Range'),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      '\$${_priceRange.start.round()} - \$${_priceRange.end.round()}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                RangeSlider(
                  values: _priceRange,
                  min: 20,
                  max: 180,
                  divisions: 16,
                  activeColor: AppColors.primary,
                  onChanged: (v) {
                    setModalState(() => _priceRange = v);
                    setState(() {});
                  },
                ),
                const SizedBox(height: 12),

                // Sort
                Text(s.t('តម្រៀបតាម', 'Sort By'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(s.t('ពេញនិយម', 'Popular')),
                      selected: _sortBy == 'popular',
                      onSelected: (_) {
                        setModalState(() => _sortBy = 'popular');
                        setState(() {});
                      },
                    ),
                    ChoiceChip(
                      label: Text(s.t('តម្លៃទាប→ខ្ពស់', 'Price: Low→High')),
                      selected: _sortBy == 'price_asc',
                      onSelected: (_) {
                        setModalState(() => _sortBy = 'price_asc');
                        setState(() {});
                      },
                    ),
                    ChoiceChip(
                      label: Text(s.t('តម្លៃខ្ពស់→ទាប', 'Price: High→Low')),
                      selected: _sortBy == 'price_desc',
                      onSelected: (_) {
                        setModalState(() => _sortBy = 'price_desc');
                        setState(() {});
                      },
                    ),
                    ChoiceChip(
                      label: Text(s.t('ថ្មីបំផុត', 'Newest')),
                      selected: _sortBy == 'newest',
                      onSelected: (_) {
                        setModalState(() => _sortBy = 'newest');
                        setState(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(s.t('អនុវត្តតម្រង', 'Apply Filters')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final selectedCategory = ref.watch(shopCategoryFilterProvider);
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final brands = ref.watch(brandsProvider).asData?.value ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('កាតាឡុកស្បែកជើង', 'Shop Catalog')),
        actions: [
          IconButton(
            tooltip: s.t('តារាងវាស់ទំហំជើង', 'Size Guide'),
            icon: const Icon(Icons.straighten_rounded),
            onPressed: () => SizeGuideSheet.show(context),
          ),
          IconButton(
            tooltip: s.t('តម្រង', 'Filters'),
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _openFilterSheet(brands),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: s.t(
                  'ស្វែងរកតាមឈ្មោះ ម៉ាក ឬប្រភេទ...',
                  'Search by shoe name, brand, category...',
                ),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _search = '');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Category Chips
          categoriesAsync.when(
            data: (cats) => SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s.t('ទាំងអស់', 'All')),
                      selected: selectedCategory == 'all',
                      onSelected: (_) => ref
                          .read(shopCategoryFilterProvider.notifier)
                          .select('all'),
                    ),
                  ),
                  ...cats.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s.isKm ? c.khmerName : c.name),
                        selected: selectedCategory == c.id,
                        onSelected: (_) => ref
                            .read(shopCategoryFilterProvider.notifier)
                            .select(c.id),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),

          // Product Grid
          Expanded(
            child: productsAsync.when(
              data: (all) {
                final filtered = _applyFilters(all, selectedCategory);
                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.search_off_rounded,
                            size: 56, color: Colors.grey),
                        const SizedBox(height: 12),
                        Text(
                          s.t('រកមិនឃើញស្បែកជើងដែលត្រូវនឹងតម្រងទេ',
                              'No shoes match your filters'),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: filtered.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 230,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 295,
                  ),
                  itemBuilder: (context, idx) =>
                      ProductCard(product: filtered[idx]),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(e.toString())),
            ),
          ),
        ],
      ),
    );
  }
}
