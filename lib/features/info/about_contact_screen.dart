import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

class AboutContactScreen extends ConsumerWidget {
  const AboutContactScreen({super.key});

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('អំពីហាង & ទំនាក់ទំនង', 'About Us & Contact')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.storefront_rounded,
                          color: AppColors.primary, size: 22),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'StepUp Shoes Cambodia',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.t(
                      'ហាងលក់ស្បែកជើងគ្រប់ប្រភេទគុណភាពខ្ពស់នៅកម្ពុជា — Sneakers, Formal, Casual និង Sandals ជាមួយសេវាដឹកជញ្ជូនរហ័សទូទាំង ២៥ រាជធានី-ខេត្ត។',
                      'Your everyday & all-type footwear destination in Cambodia — Sneakers, Formal, Casual, and Sandals with fast nationwide delivery.',
                    ),
                    style: const TextStyle(height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.location_on_outlined,
                      color: AppColors.primary),
                  title: Text(s.t('ទីតាំង Showroom', 'Phnom Penh Showroom')),
                  subtitle: Text(s.t(
                      AppConfig.showroomAddressKm, AppConfig.showroomAddressEn)),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _launch(
                      'https://maps.google.com/?q=Russian+Federation+Blvd+Phnom+Penh'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.phone_outlined, color: AppColors.green),
                  title: Text(s.t('លេខទូរស័ព្ទ', 'Hotline')),
                  subtitle: const Text(AppConfig.contactPhone),
                  onTap: () => _launch('tel:+85512888999'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.email_outlined,
                      color: AppColors.secondary),
                  title: Text(s.t('អ៊ីមែល', 'Email')),
                  subtitle: const Text(AppConfig.contactEmail),
                  onTap: () => _launch('mailto:${AppConfig.contactEmail}'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: AppColors.green.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined,
                      color: AppColors.green, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('គោលការណ៍ប្តូរទំហំ ៧ ថ្ងៃ',
                              '7-Day Size Exchange Policy'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.green),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.t(
                            'មិនត្រូវជើងអាចប្តូរ Size ថ្មីបានដោយឥតគិតថ្លៃក្នុងរយៈពេល ៧ ថ្ងៃ (ស្បែកជើងត្រូវនៅស្អាតដូចដើម)។',
                            'Free size exchange within 7 days of delivery as long as shoes are unworn.',
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
