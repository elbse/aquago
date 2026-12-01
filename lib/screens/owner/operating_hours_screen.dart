import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/settings_validators.dart';
import '../../models/station_settings.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/custom_button.dart';

class OperatingHoursScreen extends StatefulWidget {
  const OperatingHoursScreen({super.key});
  @override
  State<OperatingHoursScreen> createState() => _OperatingHoursScreenState();
}

class _OperatingHoursScreenState extends State<OperatingHoursScreen> {
  late Map<String, StationHours> _hours =
      StationSettingsService.instance.settings.hours;
  bool _initialized = false;
  bool _saving = false;

  static const _days = [
    ('mon', 'Monday'),
    ('tue', 'Tuesday'),
    ('wed', 'Wednesday'),
    ('thu', 'Thursday'),
    ('fri', 'Friday'),
    ('sat', 'Saturday'),
    ('sun', 'Sunday'),
  ];

  Future<void> _pick(String day, bool isOpen) async {
    final current = _hours[day]!;
    final initial = TimeOfDay(
      hour: int.parse((isOpen ? current.open : current.close).split(':')[0]),
      minute: int.parse((isOpen ? current.open : current.close).split(':')[1]),
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      _hours[day] = StationHours(
        open: isOpen ? value : current.open,
        close: isOpen ? current.close : value,
        closed: current.closed,
      );
    });
  }

  Future<void> _save() async {
    for (final day in _days) {
      final value = _hours[day.$1]!;
      if (!value.closed && !isValidHours(value.open, value.close)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${day.$2}: opening time must be before closing time',
            ),
          ),
        );
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final service = StationSettingsService.instance;
      await service.save(service.settings.copyWith(hours: _hours));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Operating hours saved')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Operating hours')),
      body: AnimatedBuilder(
        animation: StationSettingsService.instance,
        builder: (context, _) {
          if (!_initialized) {
            _hours = Map<String, StationHours>.from(
              StationSettingsService.instance.settings.hours,
            );
            _initialized = true;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    for (final day in _days) {
                      _hours[day.$1] = const StationHours(
                        open: '07:00',
                        close: '19:00',
                        closed: false,
                      );
                    }
                  });
                },
                icon: const Icon(LucideIcons.copy),
                label: const Text('Apply 7 AM–7 PM to all days'),
              ),
              const SizedBox(height: 12),
              for (final day in _days)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                day.$2,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Switch(
                              value: _hours[day.$1]!.closed,
                              onChanged: (closed) => setState(
                                () => _hours[day.$1] = StationHours(
                                  open: _hours[day.$1]!.open,
                                  close: _hours[day.$1]!.close,
                                  closed: closed,
                                ),
                              ),
                            ),
                            Text(_hours[day.$1]!.closed ? 'Closed' : 'Open'),
                          ],
                        ),
                        if (!_hours[day.$1]!.closed)
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => _pick(day.$1, true),
                                child: Text('Open ${_hours[day.$1]!.open}'),
                              ),
                              TextButton(
                                onPressed: () => _pick(day.$1, false),
                                child: Text('Close ${_hours[day.$1]!.close}'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Save hours',
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          );
        },
      ),
    );
  }
}
