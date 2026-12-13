import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/notification_dialog.dart';
import '../../data/app_store.dart';
import '../../models/dispatch_planner.dart';
import '../../models/rider_vehicle.dart';
import '../../models/settings_validators.dart';
import '../../models/user_profile.dart';
import '../../services/staff_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/status_chip.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key, this.initialRiderUid});

  final String? initialRiderUid;

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

IconData _vehicleIcon(RiderVehicleType? type) => switch (type) {
  RiderVehicleType.motorcycle => LucideIcons.motorbike,
  RiderVehicleType.tricycle => LucideIcons.busFront,
  RiderVehicleType.bicycle => LucideIcons.bike,
  RiderVehicleType.van => LucideIcons.van,
  RiderVehicleType.other || null => LucideIcons.carFront,
};

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  // ── Add rider ──────────────────────────────────────────────────────────

  Future<void> _addRider() async {
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final vehicleLabel = TextEditingController();
    final plateNumber = TextEditingController();
    var saving = false;
    var includeVehicle = false;
    var setCapacity = false;
    var vehicleType = RiderVehicleType.motorcycle;
    int? capacityGallons;
    String? setupEmail;

    final confirmed = await showFormSheet<bool>(
      context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> submit() async {
            if (name.text.trim().isEmpty ||
                validatePhone(phone.text) != null ||
                !isValidEmailAddress(email.text)) {
              showNotification(
                sheetContext,
                'Enter a name, valid email, and valid phone',
                title: 'Check rider details',
              );
              return;
            }
            final vehicle = includeVehicle
                ? RiderVehicle(
                    type: vehicleType,
                    label: vehicleLabel.text,
                    plateNumber: plateNumber.text,
                    capacityGallons: setCapacity
                        ? capacityGallons ??
                              RiderVehicle.suggestedCapacity(vehicleType)
                        : null,
                  )
                : const RiderVehicle();
            final vehicleError = vehicle.validate();
            if (vehicleError != null) {
              showNotification(
                sheetContext,
                vehicleError,
                title: 'Check vehicle details',
              );
              return;
            }
            setSheetState(() => saving = true);
            try {
              setupEmail = await StaffService.instance.createRider(
                name: name.text,
                email: email.text,
                phone: phone.text,
                vehicleDetails: vehicle,
              );
              if (sheetContext.mounted) Navigator.of(sheetContext).pop(true);
            } on RiderProfileWriteFailure catch (error) {
              setSheetState(() => saving = false);
              if (!sheetContext.mounted) return;
              showNotification(
                sheetContext,
                '${error.message} The Auth account exists; retry saving its profile.',
                title: 'Could not save rider profile',
                actionLabel: 'Retry',
                onAction: () async {
                  setSheetState(() => saving = true);
                  try {
                    setupEmail = await StaffService.instance
                        .retryRiderProfileWrite(error);
                    if (!sheetContext.mounted) return;
                    Navigator.of(sheetContext).pop(true);
                  } catch (retryError) {
                    if (!sheetContext.mounted) return;
                    setSheetState(() => saving = false);
                    showNotification(
                      sheetContext,
                      retryError.toString(),
                      title: 'Retry failed',
                    );
                  }
                },
              );
            } catch (error) {
              setSheetState(() => saving = false);
              if (sheetContext.mounted) {
                showNotification(
                  sheetContext,
                  error.toString(),
                  title: 'Could not add rider',
                );
              }
            }
          }

          return FormSheet(
            title: 'Add rider',
            subtitle: 'They get an email to set their password.',
            icon: LucideIcons.userRoundPlus,
            primaryLabel: 'Add rider',
            busy: saving,
            onPrimary: submit,
            children: [
              const FormSectionLabel('Contact'),
              CustomTextField(label: 'Full name', controller: name),
              const SizedBox(height: 10),
              CustomTextField(
                label: 'Email',
                controller: email,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 10),
              CustomTextField(
                label: 'Mobile number',
                hint: '09XX XXX XXXX',
                controller: phone,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              _ToggleRow(
                icon: LucideIcons.bike,
                title: 'Add vehicle details',
                subtitle: 'Optional. The rider can add these later.',
                value: includeVehicle,
                onChanged: (value) =>
                    setSheetState(() => includeVehicle = value),
              ),
              if (includeVehicle)
                _VehicleFields(
                  type: vehicleType,
                  onTypeChanged: (type) =>
                      setSheetState(() => vehicleType = type),
                  description: vehicleLabel,
                  plate: plateNumber,
                  capacityEnabled: setCapacity,
                  canToggleCapacity: true,
                  onCapacityEnabledChanged: (value) => setSheetState(() {
                    setCapacity = value;
                    if (setCapacity && capacityGallons == null) {
                      capacityGallons = RiderVehicle.suggestedCapacity(
                        vehicleType,
                      );
                    }
                  }),
                  capacity:
                      capacityGallons ??
                      RiderVehicle.suggestedCapacity(vehicleType),
                  onCapacityChanged: (value) =>
                      setSheetState(() => capacityGallons = value),
                ),
            ],
          );
        },
      ),
    );
    name.dispose();
    email.dispose();
    phone.dispose();
    vehicleLabel.dispose();
    plateNumber.dispose();
    if (confirmed == true && mounted) {
      showNotification(
        context,
        'Setup email sent to ${setupEmail ?? 'the rider'}.',
        title: 'Rider added',
        tone: DialogTone.success,
      );
    }
  }

  // ── Edit details ───────────────────────────────────────────────────────

  Future<void> _editRider(UserProfile rider) async {
    final name = TextEditingController(text: rider.name);
    final phone = TextEditingController(text: rider.phone);
    var saving = false;
    final confirmed = await showFormSheet<bool>(
      context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => FormSheet(
          title: 'Edit rider',
          subtitle: rider.email,
          icon: LucideIcons.userPen,
          primaryLabel: 'Save',
          busy: saving,
          onPrimary: () async {
            setSheetState(() => saving = true);
            try {
              await StaffService.instance.updateRider(
                rider.uid,
                name: name.text,
                phone: phone.text,
              );
              if (sheetContext.mounted) Navigator.of(sheetContext).pop(true);
            } catch (error) {
              setSheetState(() => saving = false);
              if (sheetContext.mounted) {
                showNotification(
                  sheetContext,
                  error.toString(),
                  title: 'Could not update rider',
                );
              }
            }
          },
          children: [
            CustomTextField(label: 'Full name', controller: name),
            const SizedBox(height: 10),
            CustomTextField(
              label: 'Mobile number',
              controller: phone,
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
      ),
    );
    name.dispose();
    phone.dispose();
    if (confirmed == true && mounted) {
      showNotification(context, 'Rider updated', title: 'Saved');
    }
  }

  // ── Vehicle and capacity ───────────────────────────────────────────────

  Future<void> _editVehicle(UserProfile rider) async {
    final existing = rider.riderVehicle;
    final description = TextEditingController(text: existing.label ?? '');
    final plate = TextEditingController(text: existing.plateNumber ?? '');
    var type = existing.type ?? RiderVehicleType.other;
    var setCapacity = existing.capacityGallons != null;
    var capacity = existing.capacityGallons;
    var saving = false;
    final saved = await showFormSheet<bool>(
      context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => FormSheet(
          title: 'Vehicle and capacity',
          subtitle: rider.name,
          icon: _vehicleIcon(type),
          primaryLabel: 'Save',
          busy: saving,
          onPrimary: () async {
            final vehicle = RiderVehicle(
              type: type,
              label: description.text,
              plateNumber: plate.text,
              capacityGallons: setCapacity || capacity != null
                  ? capacity ?? RiderVehicle.suggestedCapacity(type)
                  : null,
            );
            final error = vehicle.validate();
            if (error != null) {
              showNotification(
                sheetContext,
                error,
                title: 'Check vehicle details',
              );
              return;
            }
            setSheetState(() => saving = true);
            try {
              await StaffService.instance.updateRiderVehicle(
                rider.uid,
                vehicle,
              );
              if (sheetContext.mounted) Navigator.of(sheetContext).pop(true);
            } catch (error) {
              setSheetState(() => saving = false);
              if (!sheetContext.mounted) return;
              showNotification(
                sheetContext,
                error.toString(),
                title: 'Could not update vehicle',
              );
            }
          },
          children: [
            _VehicleFields(
              type: type,
              onTypeChanged: (value) => setSheetState(() => type = value),
              description: description,
              plate: plate,
              // Once set, capacity can be changed but not cleared.
              capacityEnabled: setCapacity || existing.capacityGallons != null,
              canToggleCapacity: existing.capacityGallons == null,
              onCapacityEnabledChanged: (value) => setSheetState(() {
                setCapacity = value;
                if (setCapacity && capacity == null) {
                  capacity = RiderVehicle.suggestedCapacity(type);
                } else if (!setCapacity) {
                  capacity = null;
                }
              }),
              capacity: capacity ?? RiderVehicle.suggestedCapacity(type),
              onCapacityChanged: (value) =>
                  setSheetState(() => capacity = value),
            ),
          ],
        ),
      ),
    );
    description.dispose();
    plate.dispose();
    if (saved == true && mounted) {
      showNotification(context, 'Vehicle details updated', title: 'Saved');
    }
  }

  // ── Other actions ──────────────────────────────────────────────────────

  Future<void> _toggleActive(UserProfile rider) async {
    if (rider.active) {
      final ok = await showConfirmDialog(
        context,
        title: 'Deactivate ${rider.name}?',
        message:
            "They won't be able to sign in or receive deliveries until you "
            'activate them again.',
        confirmLabel: 'Deactivate',
        tone: DialogTone.error,
        icon: LucideIcons.userX,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    try {
      await StaffService.instance.setActive(rider.uid, !rider.active);
      if (!mounted) return;
      showNotification(
        context,
        rider.active
            ? '${rider.name} was deactivated.'
            : '${rider.name} was activated.',
        title: 'Rider status updated',
        tone: DialogTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      showNotification(
        context,
        error.toString(),
        title: 'Could not update rider',
      );
    }
  }

  Future<void> _resendSetupEmail(UserProfile rider) async {
    try {
      await StaffService.instance.resendSetupEmail(rider.email);
      if (!mounted) return;
      showNotification(
        context,
        'Setup email sent to ${rider.email}.',
        title: 'Email sent',
        tone: DialogTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      showNotification(
        context,
        error.toString(),
        title: 'Could not send email',
      );
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Staff management'),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: StreamBuilder<List<UserProfile>>(
        stream: StaffService.instance.riders(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _EmptyState(
              icon: LucideIcons.wifiOff,
              title: 'Could not load riders',
              message: 'Check your connection and try again.',
              actionLabel: 'Retry',
              onAction: () => setState(() {}),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final riders = snapshot.data!.toList()
            ..sort((left, right) {
              if (left.uid == widget.initialRiderUid) return -1;
              if (right.uid == widget.initialRiderUid) return 1;
              // Active first, then on duty, then by name.
              if (left.active != right.active) return left.active ? -1 : 1;
              if (left.onDuty != right.onDuty) return left.onDuty ? -1 : 1;
              return left.name.toLowerCase().compareTo(
                right.name.toLowerCase(),
              );
            });
          if (riders.isEmpty) {
            return _EmptyState(
              icon: LucideIcons.users,
              title: 'No riders yet',
              message:
                  'Add your first rider. They get an email to set their '
                  'password, then can sign in to receive deliveries.',
              actionLabel: 'Add rider',
              onAction: _addRider,
            );
          }
          return ListenableBuilder(
            listenable: AppStore.instance,
            builder: (context, _) {
              final orders = AppStore.instance.orders;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                children: [
                  _SummaryStrip(riders: riders),
                  const SizedBox(height: 16),
                  for (final rider in riders)
                    _RiderCard(
                      rider: rider,
                      load: computeLoad(rider, orders),
                      highlighted: rider.uid == widget.initialRiderUid,
                      onEdit: () => _editRider(rider),
                      onVehicle: () => _editVehicle(rider),
                      onToggleActive: () => _toggleActive(rider),
                      onResendEmail: rider.email.isEmpty
                          ? null
                          : () => _resendSetupEmail(rider),
                    ),
                ],
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addRider,
        icon: const Icon(LucideIcons.userRoundPlus),
        label: const Text('Add rider'),
      ),
    );
  }
}

// ── Pieces ───────────────────────────────────────────────────────────────────

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.riders});
  final List<UserProfile> riders;

  @override
  Widget build(BuildContext context) {
    final active = riders.where((r) => r.active).length;
    final onDuty = riders.where((r) => r.active && r.onDuty).length;
    final noCapacity = riders
        .where((r) => r.active && r.riderVehicle.capacityGallons == null)
        .length;
    Widget tile(String value, String label, IconData icon, Color color) =>
        Expanded(
          child: AppCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(height: 6),
                Text(value, style: context.tTitle.copyWith(fontSize: 20)),
                Text(label, style: context.tBody.copyWith(fontSize: 11)),
              ],
            ),
          ),
        );
    return Row(
      children: [
        tile('$active', 'Active riders', LucideIcons.users, AppColors.primary),
        const SizedBox(width: 10),
        tile('$onDuty', 'On duty now', LucideIcons.radio, AppColors.success),
        const SizedBox(width: 10),
        tile(
          '$noCapacity',
          'Need capacity',
          LucideIcons.triangleAlert,
          noCapacity > 0 ? AppColors.warning : AppColors.dotInactive,
        ),
      ],
    );
  }
}

enum _RiderAction { edit, vehicle, email, toggle }

class _RiderCard extends StatelessWidget {
  const _RiderCard({
    required this.rider,
    required this.load,
    required this.highlighted,
    required this.onEdit,
    required this.onVehicle,
    required this.onToggleActive,
    required this.onResendEmail,
  });

  final UserProfile rider;
  final RiderLoad load;
  final bool highlighted;
  final VoidCallback onEdit;
  final VoidCallback onVehicle;
  final VoidCallback onToggleActive;
  final VoidCallback? onResendEmail;

  @override
  Widget build(BuildContext context) {
    final vehicle = rider.riderVehicle;
    final capacity = load.capacity;
    final live = rider.active && rider.onDuty;
    final hasDescription = (vehicle.label ?? '').isNotEmpty;
    final hasPlate = (vehicle.plateNumber ?? '').isNotEmpty;
    final hasEmergency = (rider.emergencyContactName ?? '').isNotEmpty;

    return Opacity(
      opacity: rider.active ? 1 : 0.7,
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        borderColor: highlighted ? AppColors.primary : AppColors.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Identity
            Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    InitialsAvatar(rider.name, size: 46),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: live ? AppColors.success : AppColors.dotInactive,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rider.name.isEmpty ? 'Unnamed rider' : rider.name,
                        style: context.tTitle,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        [
                          if (rider.phone.isNotEmpty) rider.phone,
                          if (rider.email.isNotEmpty) rider.email,
                        ].join(' · '),
                        style: context.tBody.copyWith(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<_RiderAction>(
                  tooltip: 'Rider actions',
                  icon: const Icon(
                    LucideIcons.ellipsisVertical,
                    color: AppColors.textSecondary,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  color: AppColors.surface,
                  surfaceTintColor: Colors.transparent,
                  onSelected: (action) => switch (action) {
                    _RiderAction.edit => onEdit(),
                    _RiderAction.vehicle => onVehicle(),
                    _RiderAction.email => onResendEmail?.call(),
                    _RiderAction.toggle => onToggleActive(),
                  },
                  itemBuilder: (context) => [
                    _menuItem(_RiderAction.edit, LucideIcons.userPen, 'Edit details'),
                    _menuItem(
                      _RiderAction.vehicle,
                      LucideIcons.bike,
                      'Vehicle and capacity',
                    ),
                    if (onResendEmail != null)
                      _menuItem(
                        _RiderAction.email,
                        LucideIcons.mail,
                        'Resend setup email',
                      ),
                    const PopupMenuDivider(),
                    _menuItem(
                      _RiderAction.toggle,
                      rider.active ? LucideIcons.userX : LucideIcons.userCheck,
                      rider.active ? 'Deactivate' : 'Activate',
                      danger: rider.active,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusChip(
                  rider.active ? 'Active' : 'Inactive',
                  tone: rider.active ? Tone.success : Tone.neutral,
                ),
                if (rider.active)
                  StatusChip(
                    rider.onDuty ? 'On duty' : 'Off duty',
                    tone: rider.onDuty ? Tone.info : Tone.neutral,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Vehicle
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _vehicleIcon(vehicle.type),
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            vehicle.type == null
                                ? 'No vehicle details'
                                : hasDescription
                                ? '${vehicle.type!.label} · ${vehicle.label}'
                                : vehicle.type!.label,
                            style: context.tBody.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (hasPlate)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              vehicle.plateNumber!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (capacity == null)
                      InkWell(
                        onTap: onVehicle,
                        borderRadius: BorderRadius.circular(8),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.triangleAlert,
                              size: 15,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Set capacity so trips can be planned',
                                style: context.tBody.copyWith(
                                  fontSize: 12,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                            Text(
                              'Set',
                              style: context.tTitle.copyWith(
                                fontSize: 12,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Next trip',
                              style: context.tBody.copyWith(fontSize: 12),
                            ),
                          ),
                          Text(
                            '${load.nextTrip} of $capacity containers',
                            style: context.tTitle.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: capacity == 0
                              ? 0
                              : (load.nextTrip / capacity).clamp(0, 1),
                          minHeight: 6,
                          color: load.nextTrip > capacity
                              ? AppColors.error
                              : AppColors.primary,
                        ),
                      ),
                    ],
                    if (load.onTheRoad > 0) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.truck,
                            size: 14,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'On the road: ${load.onTheRoad} containers',
                            style: context.tBody.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (hasEmergency) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    LucideIcons.phoneCall,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Emergency: ${rider.emergencyContactName}'
                      '${(rider.emergencyContactPhone ?? '').isEmpty ? '' : ' · ${rider.emergencyContactPhone}'}',
                      style: context.tBody.copyWith(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  PopupMenuItem<_RiderAction> _menuItem(
    _RiderAction value,
    IconData icon,
    String label, {
    bool danger = false,
  }) {
    final color = danger ? AppColors.errorText : AppColors.textPrimary;
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: color)),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: value ? AppColors.primaryLight : AppColors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: value ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.tTitle.copyWith(fontSize: 14)),
                  Text(subtitle, style: context.tBody.copyWith(fontSize: 11)),
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// Vehicle type, description, plate and capacity, shared by the add-rider
/// and vehicle forms.
class _VehicleFields extends StatelessWidget {
  const _VehicleFields({
    required this.type,
    required this.onTypeChanged,
    required this.description,
    required this.plate,
    required this.capacityEnabled,
    required this.canToggleCapacity,
    required this.onCapacityEnabledChanged,
    required this.capacity,
    required this.onCapacityChanged,
  });

  final RiderVehicleType type;
  final ValueChanged<RiderVehicleType> onTypeChanged;
  final TextEditingController description;
  final TextEditingController plate;
  final bool capacityEnabled;
  final bool canToggleCapacity;
  final ValueChanged<bool> onCapacityEnabledChanged;
  final int capacity;
  final ValueChanged<int> onCapacityChanged;

  @override
  Widget build(BuildContext context) {
    final suggested = RiderVehicle.suggestedCapacity(type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSectionLabel('Vehicle type'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in RiderVehicleType.values)
              ChoiceChip(
                avatar: Icon(
                  _vehicleIcon(value),
                  size: 16,
                  color: value == type
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
                label: Text(value.label),
                selected: value == type,
                onSelected: (_) => onTypeChanged(value),
              ),
          ],
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Vehicle description',
          hint: 'For example, Honda XRM 125, blue',
          controller: description,
          maxLength: 60,
        ),
        const SizedBox(height: 4),
        CustomTextField(
          label: 'Plate number',
          controller: plate,
          maxLength: 12,
        ),
        const FormSectionLabel('Capacity'),
        if (canToggleCapacity)
          _ToggleRow(
            icon: LucideIcons.package,
            title: 'Set how many it carries',
            subtitle: 'Used to plan trips and warn about overloading.',
            value: capacityEnabled,
            onChanged: onCapacityEnabledChanged,
          ),
        if (capacityEnabled) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '5-gallon containers per trip',
                      style: context.tTitle.copyWith(fontSize: 14),
                    ),
                    Text(
                      'Suggested for a ${type.label.toLowerCase()}: $suggested',
                      style: context.tBody.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              QtyStepper(
                value: capacity,
                min: 1,
                max: 100,
                onChanged: onCapacityChanged,
              ),
            ],
          ),
          if (capacity != suggested)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => onCapacityChanged(suggested),
                child: Text('Use suggested ($suggested)'),
              ),
            ),
        ] else if (!canToggleCapacity)
          const SizedBox.shrink()
        else
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Suggested for a ${type.label.toLowerCase()}: $suggested containers',
              style: context.tBody.copyWith(fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(title, style: context.tTitle.copyWith(fontSize: 18)),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.tBody,
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
