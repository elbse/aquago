import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/order_lifecycle.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/section_header.dart';
import 'delivery_confirmed_screen.dart';

/// The rider must take a photo before a delivery can be completed.
class ProofOfDeliveryScreen extends StatefulWidget {
  const ProofOfDeliveryScreen({super.key, required this.order});

  final Order order;

  @override
  State<ProofOfDeliveryScreen> createState() => _ProofOfDeliveryScreenState();
}

class _ProofOfDeliveryScreenState extends State<ProofOfDeliveryScreen> {
  final _picker = ImagePicker();
  late final _receivedBy = TextEditingController(
    text: widget.order.customerName,
  );
  final _note = TextEditingController();
  String? _photoPath;
  Uint8List? _photoBytes;
  bool _cashCollected = false;
  late int _gallonsReturned = widget.order.quantity;
  bool _showError = false;
  bool _saving = false;

  Order get order => widget.order;
  bool get _isCash => order.payment == PaymentMethod.cash;
  DeliveryProof get _proof => DeliveryProof(
    photoPath: _photoPath,
    hasPhoto: _photoPath != null && _photoPath!.trim().isNotEmpty,
    receivedBy: _receivedBy.text.trim(),
    deliveredAt: DateTime.now(),
    cashCollected: _isCash && _cashCollected,
    gallonsReturned: _gallonsReturned,
    note: _note.text.trim(),
  );
  bool get _ready => OrderLifecycle.proofProblem(_proof, order.payment) == null;

  @override
  void dispose() {
    _receivedBy.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 60,
        maxWidth: 1280,
      );
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        if (bytes.lengthInBytes > 700 * 1024) {
          showToast(
            context,
            'The photo is too large to upload. Retake it closer to the gallons.',
          );
          return;
        }
        setState(() {
          _photoPath = file.path;
          _photoBytes = bytes;
          _showError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'Could not open the camera. Check camera permission.',
        );
      }
    }
  }

  Future<void> _confirm() async {
    if (_saving) return;
    if (!_ready) {
      setState(() => _showError = true);
      showToast(
        context,
        _photoPath == null
            ? 'Take a photo to confirm this delivery.'
            : (_isCash && !_cashCollected
                  ? 'Confirm that you collected the cash.'
                  : 'Enter who received the order.'),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await AppStore.instance.deliver(
        order,
        _proof,
        photoBytes: _photoBytes,
      );
    } on LifecycleException catch (error) {
      if (!mounted) return;
      showToast(context, error.message);
      return;
    } catch (error) {
      if (!mounted) return;
      showToast(context, error.toString());
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => DeliveryConfirmedScreen(order: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stamp = '${dayTimeLabel(DateTime.now())} · ${order.address}';

    return Scaffold(
      appBar: AppBar(title: const Text('Proof of delivery')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(order.customerName, style: context.tTitle),
                      Text(
                        '${order.id} · ${order.quantity} gallons',
                        style: context.tBody,
                      ),
                    ],
                  ),
                ),
                Text(peso(order.total), style: context.tTitle),
              ],
            ),
          ),
          const SectionHeader('1. Photo of delivered gallons'),
          if (_photoPath == null)
            InkWell(
              onTap: _takePhoto,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 170,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _showError ? AppColors.error : AppColors.dotInactive,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      LucideIcons.camera,
                      size: 38,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 8),
                    Text('Take photo', style: context.tTitle),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Show the gallons at the door or with the customer',
                        textAlign: TextAlign.center,
                        style: context.tBody.copyWith(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Stack(
              children: [
                ProofPhoto(
                  proof: DeliveryProof(
                    photoPath: _photoPath,
                    receivedBy: '',
                    deliveredAt: DateTime.now(),
                    cashCollected: false,
                    gallonsReturned: 0,
                  ),
                  stamp: stamp,
                  height: 190,
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: FilledButton(
                    onPressed: _takePhoto,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primaryDark,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('Retake'),
                  ),
                ),
              ],
            ),
          if (_showError && _photoPath == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Take a photo to confirm this delivery.',
                style: context.tBody.copyWith(
                  color: AppColors.errorText,
                  fontSize: 12,
                ),
              ),
            ),
          const SectionHeader('2. Received by'),
          CustomTextField(
            label: 'Name of the person who received it',
            controller: _receivedBy,
            prefixIcon: LucideIcons.userRound,
            textInputAction: TextInputAction.next,
            readOnly: true,
          ),
          const SectionHeader('3. Payment and gallons'),
          AppCard(
            child: Column(
              children: [
                if (_isCash)
                  InkWell(
                    onTap: () =>
                        setState(() => _cashCollected = !_cashCollected),
                    child: Row(
                      children: [
                        Icon(
                          _cashCollected
                              ? LucideIcons.squareCheck
                              : LucideIcons.square,
                          color: _cashCollected
                              ? AppColors.success
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('Cash collected', style: context.tTitle),
                        ),
                        Text(peso(order.total), style: context.tTitle),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.circleCheck,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Paid by GCash', style: context.tTitle),
                      ),
                      Text(peso(order.total), style: context.tTitle),
                    ],
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Empty gallons collected',
                        style: context.tTitle.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    QtyStepper(
                      value: _gallonsReturned,
                      min: 0,
                      max: 20,
                      onChanged: (v) => setState(() => _gallonsReturned = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
              hintText: 'Add a note, optional',
              prefixIcon: Icon(LucideIcons.stickyNote),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _confirm,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.circleCheck),
              label: Text(_saving ? 'Saving delivery…' : 'Confirm delivery'),
              style: FilledButton.styleFrom(
                backgroundColor: _ready
                    ? AppColors.primary
                    : AppColors.dotInactive,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _ready
                ? 'The photo, time, and place are saved with this order.'
                : 'Add a photo${_isCash ? ' and confirm the cash' : ''} to finish.',
            textAlign: TextAlign.center,
            style: context.tBody.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
