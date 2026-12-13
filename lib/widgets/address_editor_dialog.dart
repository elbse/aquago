import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../models/saved_address.dart';
import '../screens/customer/map_picker_screen.dart';
import '../services/address_service.dart';
import 'custom_text_field.dart';

class AddressEditorDialog extends StatefulWidget {
  const AddressEditorDialog({super.key, required this.uid, this.existing});

  final String uid;
  final SavedAddress? existing;

  @override
  State<AddressEditorDialog> createState() => _AddressEditorDialogState();
}

class _AddressEditorDialogState extends State<AddressEditorDialog> {
  late final TextEditingController _addressController = TextEditingController(
    text: widget.existing?.address ?? '',
  );
  late String _label = widget.existing?.label ?? 'Home';
  LatLng? _pin;

  /// New addresses become the delivery address unless unticked.
  late bool _makeDefault = widget.existing == null;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing?.latitude != null && existing?.longitude != null) {
      _pin = LatLng(existing!.latitude!, existing.longitude!);
    }
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickPin() async {
    final result = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => MapPickerScreen(initial: _pin)),
    );
    if (mounted && result != null) {
      setState(() {
        _pin = result;
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final address = _addressController.text.trim();
    if (address.isEmpty) {
      setState(() => _error = 'Enter a delivery address.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final existing = widget.existing;
      if (existing == null) {
        await AddressService.instance.add(
          uid: widget.uid,
          label: _label,
          address: address,
          latitude: _pin?.latitude,
          longitude: _pin?.longitude,
          makeDefault: _makeDefault,
        );
      } else {
        await AddressService.instance.update(
          uid: widget.uid,
          address: SavedAddress(
            id: existing.id,
            label: _label,
            address: address,
            isDefault: existing.isDefault,
            createdAt: existing.createdAt,
            latitude: _pin?.latitude,
            longitude: _pin?.longitude,
          ),
          makeDefault: _makeDefault,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing == null ? 'Add address' : 'Edit address'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _label,
            style: Theme.of(context).textTheme.bodyLarge,
            items: const [
              DropdownMenuItem(value: 'Home', child: Text('Home')),
              DropdownMenuItem(value: 'Work', child: Text('Work')),
              DropdownMenuItem(value: 'Other', child: Text('Other')),
            ],
            onChanged: _saving
                ? null
                : (value) {
                    if (value != null) setState(() => _label = value);
                  },
          ),
          const SizedBox(height: 12),
          CustomTextField(label: 'Address', controller: _addressController),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _saving ? null : _pickPin,
            icon: const Icon(Icons.location_on),
            label: Text(_pin == null ? 'Set pin' : 'Pin added'),
          ),
          if (existing?.isDefault != true)
            CheckboxListTile(
              value: _makeDefault,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _makeDefault = value ?? false),
              title: const Text('Use as my delivery address'),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
