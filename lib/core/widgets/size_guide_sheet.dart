import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class SizeGuideSheet extends ConsumerStatefulWidget {
  const SizeGuideSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const SizeGuideSheet(),
    );
  }

  @override
  ConsumerState<SizeGuideSheet> createState() => _SizeGuideSheetState();
}

class _SizeGuideSheetState extends ConsumerState<SizeGuideSheet> {
  final _cmController = TextEditingController(text: '26.0');
  int? _recommendedEu = 41;

  static const _sizeChart = [
    (eu: 38, us: 6.0, cm: 24.0),
    (eu: 39, us: 6.5, cm: 24.5),
    (eu: 40, us: 7.5, cm: 25.2),
    (eu: 41, us: 8.0, cm: 26.0),
    (eu: 42, us: 9.0, cm: 26.7),
    (eu: 43, us: 10.0, cm: 27.3),
    (eu: 44, us: 10.5, cm: 28.0),
    (eu: 45, us: 11.5, cm: 28.7),
  ];

  void _calculate() {
    final cm = double.tryParse(_cmController.text.trim());
    if (cm == null || cm < 22 || cm > 31) {
      setState(() => _recommendedEu = null);
      return;
    }
    int bestEu = 45;
    for (final row in _sizeChart) {
      if (cm <= row.cm + 0.3) {
        bestEu = row.eu;
        break;
      }
    }
    setState(() => _recommendedEu = bestEu);
  }

  @override
  void dispose() {
    _cmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.92,
      minChildSize: 0.5,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.straighten_rounded, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.t('តារាងវាស់ទំហំជើង (EU Size Guide)',
                      'Foot Measurement & EU Size Guide'),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('គណនាទំហំជើងស្វ័យប្រវត្តិ (cm → EU)',
                      'Auto Size Calculator (cm → EU)'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cmController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: s.t('ប្រវែងជើង (cm)', 'Foot Length (cm)'),
                          suffixText: 'cm',
                        ),
                        onChanged: (_) => _calculate(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _calculate,
                      child: Text(s.t('គណនា', 'Calc')),
                    ),
                  ],
                ),
                if (_recommendedEu != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.check_circle,
                          color: AppColors.green, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        s.t(
                          'ទំហំដែលណែនាំសម្រាប់អ្នក៖ EU $_recommendedEu',
                          'Recommended size for you: EU $_recommendedEu',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          DataTable(
            headingRowColor: WidgetStateProperty.all(
              AppColors.primary.withValues(alpha: 0.12),
            ),
            columns: [
              DataColumn(label: Text(s.t('ទំហំ EU', 'EU Size'))),
              DataColumn(label: Text(s.t('ទំហំ US', 'US Size'))),
              DataColumn(label: Text(s.t('ប្រវែង (cm)', 'Length (cm)'))),
            ],
            rows: _sizeChart
                .map(
                  (r) => DataRow(
                    selected: _recommendedEu == r.eu,
                    cells: [
                      DataCell(Text('EU ${r.eu}',
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text('${r.us}')),
                      DataCell(Text('${r.cm} cm')),
                    ],
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lightbulb_outline_rounded,
                  size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.t(
                    'គន្លឹះ៖ ប្រសិនបើជើងអ្នកទូលាយ សូមជ្រើសរើសទំហំធំជាង ១ លេខ។ ហាងយើងផ្តល់ជូនការប្តូរ Size ឥតគិតថ្លៃក្នុងរយៈពេល ៧ ថ្ងៃ!',
                    'Tip: If you have wide feet, go 1 size up. We offer free 7-day size exchange!',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
