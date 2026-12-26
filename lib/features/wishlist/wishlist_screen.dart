import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/app_providers.dart';
import '../../core/widgets/product_card.dart';

class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final wishlist = ref.watch(wishlistProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('បញ្ជីចូលចិត្ត (${wishlist.length})',
            'Wishlist (${wishlist.length})')),
      ),
      body: wishlist.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.favorite_border_rounded,
                        size: 72, color: Colors.grey),
                    const SizedBox(height: 14),
                    Text(
                      s.t('មិនទាន់មានស្បែកជើងក្នុងបញ្ជីចូលចិត្តទេ',
                          'Your wishlist is empty'),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.go('/shop'),
                      child: Text(s.t('ស្វែងរកស្បែកជើង', 'Explore Shoes')),
                    ),
                  ],
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: wishlist.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 230,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
                mainAxisExtent: 295,
              ),
              itemBuilder: (_, idx) => ProductCard(product: wishlist[idx]),
            ),
    );
  }
}
