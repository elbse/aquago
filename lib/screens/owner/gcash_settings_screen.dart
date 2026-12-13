import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/notification_dialog.dart';
import '../../models/settings_validators.dart';
import '../../services/gcash_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/section_header.dart';

/// Owner uploads the station's GCash QR code (from the GCash app:
/// Profile > My QR > Download) and the account details customers pay to.
class GcashSettingsScreen extends StatefulWidget {
  const GcashSettingsScreen({super.key});

  @override
  State<GcashSettingsScreen> createState() => _GcashSettingsScreenState();
}

class _GcashSettingsScreenState extends State<GcashSettingsScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _newQr;
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _pickQr() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1000,
        imageQuality: 90,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > kMaxGcashQrBytes) {
        showNotification(
          context,
          'Crop the screenshot to just the QR code and try again.',
          title: 'Image too large',
        );
        return;
      }
      setState(() => _newQr = bytes);
    } catch (_) {
      if (!mounted) return;
      showNotification(
        context,
        'Could not open your photos. Check the app\'s photo permission.',
        title: 'Could not pick image',
      );
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final service = GcashSettingsService.instance;
    if (_newQr == null && !service.settings.isReady) {
      showNotification(
        context,
        'Upload your GCash QR code first.',
        title: 'QR code missing',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await service.save(
        accountName: _name.text,
        accountNumber: normalizePhone(_number.text),
        qrImage: _newQr,
      );
      if (!mounted) return;
      setState(() => _newQr = null);
      showNotification(context, 'GCash details saved', title: 'Saved');
    } catch (error) {
      if (!mounted) return;
      showNotification(context, error.toString(), title: 'Could not save');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GCash QR payment')),
      body: ListenableBuilder(
        listenable: GcashSettingsService.instance,
        builder: (context, _) {
          final service = GcashSettingsService.instance;
          if (service.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_initialized) {
            _name.text = service.settings.accountName;
            _number.text = service.settings.accountNumber;
            _initialized = true;
          }
          final preview = _newQr ?? service.settings.qrImage;
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Text(
                  'Customers who choose GCash scan this QR code, pay, and '
                  'send you the reference number. Check it in your GCash '
                  'transaction history, then confirm the payment on the order.',
                  style: context.tBody,
                ),
                const SectionHeader('QR code'),
                AppCard(
                  child: Column(
                    children: [
                      if (preview != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Image.memory(
                            preview,
                            width: 220,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Column(
                            children: [
                              const Icon(
                                LucideIcons.qrCode,
                                size: 48,
                                color: AppColors.dotInactive,
                              ),
                              const SizedBox(height: 8),
                              Text('No QR code yet', style: context.tBody),
                            ],
                          ),
                        ),
                      if (_newQr != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'New QR code, not saved yet',
                          style: context.tBody.copyWith(
                            color: AppColors.warning,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      CustomButton(
                        label: preview == null
                            ? 'Upload QR code'
                            : 'Replace QR code',
                        icon: LucideIcons.imageUp,
                        isOutlined: true,
                        onPressed: _pickQr,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'In GCash, open your profile, tap My QR and save it. '
                        'Then upload that image here.',
                        textAlign: TextAlign.center,
                        style: context.tBody.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SectionHeader('Account details'),
                CustomTextField(
                  label: 'Account name',
                  hint: 'As shown in GCash, e.g. JUAN D.',
                  controller: _name,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter the GCash account name'
                      : null,
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  label: 'GCash number',
                  controller: _number,
                  keyboardType: TextInputType.phone,
                  validator: validatePhone,
                ),
                const SizedBox(height: 16),
                CustomButton(
                  label: 'Save',
                  isLoading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
