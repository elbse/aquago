import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/container_ledger.dart';
import '../../models/order.dart';
import '../../models/order_lifecycle.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/section_header.dart';
import 'delivery_confirmed_screen.dart';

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
  bool _showError = false;
  bool _saving = false;

  // Container tracking
  /// Refill containers handed over; sold containers are fixed by the order.
  late int _containersDelivered = widget.order.refillQuantity;
  late int _emptiesCollected = 0;
  int _customerHeld = 0; // fetched from Firestore on init
  bool _heldLoaded = false;
  bool _heldFailed = false;

  Order get order => widget.order;
  bool get _isCash => order.payment == PaymentMethod.cash;

  /// Orders placed before container tracking have no option: derive it the
  /// way the order screen would have (no refill items -> buy, a customer who
  /// holds containers -> borrow, otherwise own).
  ContainerOption? get _fallbackOption {
    if (order.containerOption != null) return null;
    return resolveOrderContainerOption(
      refillQuantity: order.refillQuantity,
      requested: null,
      heldContainers: _customerHeld,
    );
  }

  ContainerOption get _effectiveOption =>
      order.containerOption ?? _fallbackOption!;

  bool get _borrowing =>
      order.refillQuantity > 0 && _effectiveOption == ContainerOption.borrow;

  /// The rider takes station empties back: a swap, or an empty pickup.
  bool get _collectsEmpties => _borrowing || order.isPickup;

  bool get _showContainerSection =>
      _collectsEmpties || order.sellQuantity > 0;

  int get _expectedEmpties => order.isPickup
      ? (order.pickupQuantity < _customerHeld
            ? order.pickupQuantity
            : _customerHeld)
      : expectedEmpties(
          heldContainers: _customerHeld,
          containersDelivered: _containersDelivered,
        );

  int get _maxEmpties => order.isPickup
      ? _customerHeld
      : _customerHeld + _containersDelivered;

  bool get _shortReturn =>
      _collectsEmpties && _emptiesCollected < _expectedEmpties;

  DeliveryProof get _proof => DeliveryProof(
        photoPath: _photoPath,
        hasPhoto: _photoPath != null && _photoPath!.trim().isNotEmpty,
        receivedBy: _receivedBy.text.trim(),
        deliveredAt: DateTime.now(),
        cashCollected: _isCash && _cashCollected,
        gallonsReturned: _emptiesCollected,
        note: _note.text.trim(),
        containersDelivered: _containersDelivered,
        emptiesCollected: _collectsEmpties ? _emptiesCollected : 0,
        containersSold: order.sellQuantity,
      );

  bool get _ready =>
      OrderLifecycle.proofProblem(_proof, order.payment) == null;

  @override
  void initState() {
    super.initState();
    _fetchCustomerHeld();
  }

  Future<void> _fetchCustomerHeld() async {
    final customerId = order.customerId;
    if (customerId == null || customerId.isEmpty) {
      setState(() {
        _heldLoaded = true;
        _heldFailed = true;
      });
      return;
    }
    try {
      final state = await AppStore.instance.repository
          .fetchCustomerContainerState(customerId);
      if (mounted) {
        setState(() {
          _customerHeld = state?.heldContainers ?? 0;
          // Default empties = expectedEmpties based on loaded held count
          if (_collectsEmpties) _emptiesCollected = _expectedEmpties;
          _heldLoaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _heldLoaded = true;
          _heldFailed = true;
        });
      }
    }
  }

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
            'The photo is too large. Retake it closer to the gallons.',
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
        showToast(context, 'Could not open the camera. Check camera permission.');
      }
    }
  }

  Future<void> _confirm() async {
    if (_saving) return;
    if (!_heldLoaded) {
      showToast(context, 'Loading the customer\'s containers. Try again.');
      return;
    }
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
        fallbackOption: _fallbackOption,
      );
    } on LifecycleException catch (e) {
      if (!mounted) return;
      showToast(context, e.message);
      return;
    } catch (e) {
      if (!mounted) return;
      showToast(context, e.toString());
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
                        '${order.id} · ${order.itemLabel}',
                        style: context.tBody,
                      ),
                    ],
                  ),
                ),
                Text(peso(order.total), style: context.tTitle),
              ],
            ),
          ),

          // ── 1. Photo ──────────────────────────────────────────────────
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

          // ── 2. Received by ────────────────────────────────────────────
          const SectionHeader('2. Received by'),
          CustomTextField(
            label: 'Name of the person who received it',
            controller: _receivedBy,
            prefixIcon: LucideIcons.userRound,
            textInputAction: TextInputAction.next,
            readOnly: true,
          ),

          // ── 3. Payment and containers ─────────────────────────────────
          const SectionHeader('3. Payment and containers'),
          AppCard(
            child: Column(
              children: [
                // Payment row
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
                      Icon(
                        order.isGcashPaid
                            ? LucideIcons.circleCheck
                            : LucideIcons.clock,
                        color: order.isGcashPaid
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          order.isGcashPaid
                              ? 'Paid by GCash'
                              : 'GCash, station still checking',
                          style: context.tTitle,
                        ),
                      ),
                      Text(peso(order.total), style: context.tTitle),
                    ],
                  ),

                // Container rows
                if (_showContainerSection) ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),

                  // New containers sold with sell items (fixed by the order)
                  if (order.sellQuantity > 0)
                    Padding(
                      padding: EdgeInsets.only(bottom: _borrowing ? 10 : 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'New containers sold',
                              style: context.tTitle.copyWith(
                                  fontWeight: FontWeight.w500),
                            ),
                          ),
                          Text('${order.sellQuantity}', style: context.tTitle),
                        ],
                      ),
                    ),

                  // Station containers delivered — borrow only
                  if (_borrowing)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Station containers delivered',
                          style: context.tTitle.copyWith(
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                      QtyStepper(
                        value: _containersDelivered,
                        min: 1,
                        max: order.refillQuantity,
                        onChanged: (v) => setState(() {
                          _containersDelivered = v;
                          _emptiesCollected = expectedEmpties(
                            heldContainers: _customerHeld,
                            containersDelivered: v,
                          );
                        }),
                      ),
                    ],
                  ),

                  // Empties row — swaps and pickups
                  if (_collectsEmpties) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Empties collected',
                                style: context.tTitle.copyWith(
                                    fontWeight: FontWeight.w500),
                              ),
                              if (!_heldLoaded)
                                Text(
                                  'Loading what the customer holds…',
                                  style: context.tBody.copyWith(fontSize: 11),
                                )
                              else if (_heldFailed)
                                Text(
                                  'Could not load what the customer holds.',
                                  style: context.tBody.copyWith(
                                    fontSize: 11,
                                    color: AppColors.errorText,
                                  ),
                                )
                              else
                                Text(
                                  'Customer holds $_customerHeld · expect $_expectedEmpties',
                                  style: context.tBody.copyWith(fontSize: 11),
                                ),
                            ],
                          ),
                        ),
                        QtyStepper(
                          value: _emptiesCollected,
                          min: 0,
                          max: _maxEmpties,
                          onChanged: (v) =>
                              setState(() => _emptiesCollected = v),
                        ),
                      ],
                    ),

                    // Short return warning
                    if (_shortReturn) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(LucideIcons.triangleAlert,
                                size: 15, color: AppColors.warning),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${_expectedEmpties - _emptiesCollected} container(s) will remain with this customer',
                                style: context.tBody.copyWith(
                                  fontSize: 12,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ],
            ),
          ),

          // Optional note
          TextField(
            controller: _note,
            decoration: InputDecoration(
              hintText: _shortReturn
                  ? 'Why fewer empties? Optional'
                  : 'Add a note, optional',
              prefixIcon: const Icon(LucideIcons.stickyNote),
            ),
          ),
          const SizedBox(height: 20),

          // Confirm button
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
                backgroundColor:
                    _ready ? AppColors.primary : AppColors.dotInactive,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 54),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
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
