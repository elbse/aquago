import 'package:material_ui/material_ui.dart';

import '../../models/settings_validators.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class DeliveryFeeSettingsScreen extends StatefulWidget {
  const DeliveryFeeSettingsScreen({super.key});
  @override
  State<DeliveryFeeSettingsScreen> createState() =>
      _DeliveryFeeSettingsScreenState();
}

class _DeliveryFeeSettingsScreenState extends State<DeliveryFeeSettingsScreen> {
  final _fee = TextEditingController();
  final _free = TextEditingController();
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _fee.dispose();
    _free.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final fee = int.tryParse(_fee.text.trim());
    final free = int.tryParse(_free.text.trim());
    if (fee == null || !isValidDeliveryFee(fee)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Delivery fee must be from 0 to 1000')),
      );
      return;
    }
    if (free == null || !isValidFreeDeliveryGallons(free)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Free delivery minimum must be 0 or 1-100 gallons'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final service = StationSettingsService.instance;
      await service.save(
        service.settings.copyWith(
          deliveryFee: fee,
          freeDeliveryMinGallons: free,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Delivery settings saved')));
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
      appBar: AppBar(title: const Text('Delivery fee settings')),
      body: AnimatedBuilder(
        animation: StationSettingsService.instance,
        builder: (context, _) {
          if (!_initialized) {
            final settings = StationSettingsService.instance.settings;
            _fee.text = settings.deliveryFee.toString();
            _free.text = settings.freeDeliveryMinGallons.toString();
            _initialized = true;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              CustomTextField(
                label: 'Delivery fee',
                controller: _fee,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                label: 'Free delivery minimum gallons (0 = never)',
                controller: _free,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              CustomButton(label: 'Save', isLoading: _saving, onPressed: _save),
            ],
          );
        },
      ),
    );
  }
}
