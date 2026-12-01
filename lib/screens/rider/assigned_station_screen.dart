import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../services/station_settings_service.dart';
import '../../widgets/app_card.dart';

class AssignedStationScreen extends StatelessWidget {
  const AssignedStationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assigned station')),
      body: AnimatedBuilder(
        animation: StationSettingsService.instance,
        builder: (context, _) {
          final service = StationSettingsService.instance;
          if (service.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (service.error != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load the station'),
                  TextButton(
                    onPressed: service.start,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final station = service.settings;
          final now = DateTime.now();
          final open = station.isOpenAt(now);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(station.address),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: Text(station.phone)),
                        IconButton(
                          tooltip: 'Copy phone',
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: station.phone),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Phone copied')),
                            );
                          },
                          icon: const Icon(LucideIcons.copy),
                        ),
                      ],
                    ),
                    const Divider(),
                    Text("Today's hours: ${station.hoursLabel(now)}"),
                    const SizedBox(height: 8),
                    Text(open ? 'Open now' : 'Closed'),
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
