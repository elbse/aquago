import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';

class GallonTrackingScreen extends StatelessWidget {
  const GallonTrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Gallon tracking')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final holders = store.customers.where((c) => c.gallons > 0).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total containers', style: context.tBody),
                    Text('${store.totalContainers}', style: context.tHeading),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        height: 12,
                        child: Row(
                          children: [
                            Expanded(
                              flex: store.withCustomers == 0
                                  ? 1
                                  : store.withCustomers,
                              child: Container(color: AppColors.primary),
                            ),
                            Expanded(
                              flex: store.availableContainers == 0
                                  ? 1
                                  : store.availableContainers,
                              child: Container(color: const Color(0xFFBFE3F5)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _Legend(
                          AppColors.primary,
                          'With customers ${store.withCustomers}',
                        ),
                        _Legend(
                          const Color(0xFFBFE3F5),
                          'Available ${store.availableContainers}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              StatGrid(
                cards: [
                  StatCard(
                    icon: Icons.undo_rounded,
                    label: 'Returned today',
                    value: '${store.returnedToday}',
                  ),
                  StatCard(
                    icon: Icons.warning_amber_rounded,
                    label: 'Not yet returned',
                    value: '${store.notReturned}',
                  ),
                ],
              ),
              const SectionHeader('Update records'),
              for (final customer in holders)
                AppCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(customer.name, style: context.tTitle),
                            Text(
                              'Holding ${customer.gallons} gallons',
                              style: context.tBody,
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          store.recordGallons(customer, returned: 1);
                          showToast(
                            context,
                            '1 gallon returned by ${customer.name}.',
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Return'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          store.recordGallons(customer, delivered: 1);
                          showToast(
                            context,
                            '1 gallon delivered to ${customer.name}.',
                          );
                        },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Deliver'),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: context.tBody.copyWith(fontSize: 12)),
      ],
    );
  }
}
