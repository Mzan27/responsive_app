import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/size_guide_sheet.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final user = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('គណនី និងការកំណត់', 'Profile & Settings')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Account Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: user == null
                  ? Row(
                      children: [
                        const CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.primary,
                          child: Icon(Icons.person_outline,
                              color: Colors.white, size: 30),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.t('ភ្ញៀវ (Guest)', 'Guest User'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 16),
                              ),
                              Text(
                                s.t('ចូលគណនីដើម្បីគ្រប់គ្រងការបញ្ជាទិញ',
                                    'Sign in to manage orders & admin'),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => context.push('/auth'),
                          child: Text(s.t('ចូលគណនី', 'Sign In')),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: user.isAdmin
                              ? AppColors.purple
                              : AppColors.primary,
                          child: Text(
                            user.name.isNotEmpty
                                ? user.name[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 22,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    user.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16),
                                  ),
                                  if (user.isAdmin) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.purple,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'ADMIN',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(user.email,
                                  style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: s.t('ចាកចេញ', 'Sign Out'),
                          icon: const Icon(Icons.logout_rounded,
                              color: AppColors.danger),
                          onPressed: () =>
                              ref.read(authProvider.notifier).logout(),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),

          if (user?.isAdmin == true) ...[
            Card(
              color: AppColors.purple.withValues(alpha: 0.14),
              child: ListTile(
                leading: const Icon(Icons.admin_panel_settings_rounded,
                    color: AppColors.purple),
                title: Text(
                  s.t('ផ្ទាំងគ្រប់គ្រងរដ្ឋបាល (Admin Dashboard)',
                      'Admin Dashboard'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(s.t('គ្រប់គ្រងស្តុក ការបញ្ជាទិញ និង Telegram',
                    'Manage shoes, orders & Telegram alerts')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/admin'),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Menu Items
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.local_shipping_outlined,
                      color: AppColors.primary),
                  title: Text(s.t('តាមដានការដឹកជញ្ជូន', 'Track My Order')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/tracking'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.straighten_rounded,
                      color: AppColors.secondary),
                  title: Text(
                      s.t('តារាងវាស់ទំហំជើង (Size Guide)', 'EU Size Guide')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => SizeGuideSheet.show(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.storefront_outlined,
                      color: AppColors.green),
                  title: Text(
                      s.t('អំពីហាង & ទំនាក់ទំនង', 'About Us & Contact')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/about'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Preferences
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: AppColors.gold,
                  ),
                  title: Text(s.t('ផ្ទៃពណ៌ងងឹត (Dark Mode)', 'Dark Mode')),
                  value: isDark,
                  onChanged: (_) =>
                      ref.read(themeModeProvider.notifier).toggle(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.translate_rounded, color: AppColors.primary),
                  title: Text(s.t('ភាសា (Language)', 'Language')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.language_rounded,
                          size: 16, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        s.isKm ? 'ភាសាខ្មែរ (KH)' : 'English (EN)',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary),
                      ),
                    ],
                  ),
                  onTap: () => ref.read(langProvider.notifier).toggle(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
