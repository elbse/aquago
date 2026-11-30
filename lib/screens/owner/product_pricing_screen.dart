import 'package:material_ui/material_ui.dart';

import '../../models/product.dart';
import '../../models/settings_validators.dart';
import '../../models/station_settings.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/custom_button.dart';

class ProductPricingScreen extends StatefulWidget {
  const ProductPricingScreen({super.key});
  @override
  State<ProductPricingScreen> createState() => _ProductPricingScreenState();
}

class _ProductPricingScreenState extends State<ProductPricingScreen> {
  late List<StationProduct> _products = List<StationProduct>.from(
    StationSettingsService.instance.settings.products,
  );
  final _controllers = <TextEditingController>[];
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final next = <StationProduct>[];
    for (var i = 0; i < kProducts.length; i++) {
      final price = int.tryParse(_controllers[i].text.trim());
      if (price == null || !isValidPrice(price)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${kProducts[i].name}: enter a price from 1 to 10000',
            ),
          ),
        );
        return;
      }
      next.add(StationProduct(price: price, available: _products[i].available));
    }
    setState(() => _saving = true);
    try {
      final service = StationSettingsService.instance;
      await service.save(service.settings.copyWith(products: next));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Product pricing saved')));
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
      appBar: AppBar(title: const Text('Product pricing')),
      body: AnimatedBuilder(
        animation: StationSettingsService.instance,
        builder: (context, _) {
          if (!_initialized) {
            _products = List<StationProduct>.from(
              StationSettingsService.instance.settings.products,
            );
            for (final product in _products) {
              _controllers.add(
                TextEditingController(text: product.price.toString()),
              );
            }
            _initialized = true;
          }
          if (StationSettingsService.instance.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              for (var i = 0; i < kProducts.length; i++)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(kProducts[i].name),
                              Text(
                                kProducts[i].description,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: TextField(
                            controller: _controllers[i],
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Price',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Switch(
                          value: _products[i].available,
                          onChanged: (value) => setState(
                            () => _products[i] = StationProduct(
                              price: _products[i].price,
                              available: value,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Save pricing',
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
