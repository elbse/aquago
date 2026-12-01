import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../data/app_store.dart';
import '../../models/dispatch_planner.dart';
import '../../models/rider_vehicle.dart';
import '../../models/settings_validators.dart';
import '../../models/user_profile.dart';
import '../../services/staff_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/status_chip.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key, this.initialRiderUid});

  final String? initialRiderUid;

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add rider'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomTextField(label: 'Name', controller: name),
                  const SizedBox(height: 8),
                  CustomTextField(
                    label: 'Email',
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 8),
                  CustomTextField(
                    label: 'Phone',
                    controller: phone,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Add vehicle details (optional)'),
                    value: includeVehicle,
                    onChanged: (value) =>
                        setDialogState(() => includeVehicle = value ?? false),
                  ),
                  if (includeVehicle) ...[
                    _vehicleTypeSelector(
                      selected: vehicleType,
                      onSelected: (type) => setDialogState(() {
                        vehicleType = type;
                      }),
                    ),
                    CustomTextField(
                      label: 'Vehicle description',
                      hint: 'For example, Honda XRM 125, blue',
                      controller: vehicleLabel,
                      maxLength: 60,
                    ),
                    const SizedBox(height: 8),
                    CustomTextField(
                      label: 'Plate number',
                      controller: plateNumber,
                      maxLength: 12,
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Set capacity now'),
                      value: setCapacity,
                      onChanged: (value) => setDialogState(() {
                        setCapacity = value ?? false;
                        if (setCapacity && capacityGallons == null) {
                          capacityGallons = RiderVehicle.suggestedCapacity(
                            vehicleType,
                          );
                        }
                      }),
                    ),
                    if (setCapacity)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Capacity (5-gallon containers)'),
                      ),
                    if (setCapacity)
                      QtyStepper(
                        value:
                            capacityGallons ??
                            RiderVehicle.suggestedCapacity(vehicleType),
                        min: 1,
                        max: 100,
                        onChanged: (value) =>
                            setDialogState(() => capacityGallons = value),
                      ),
                    _suggestionText(vehicleType),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (name.text.trim().isEmpty ||
                          validatePhone(phone.text) != null ||
                          !isValidEmailAddress(email.text)) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Enter a name, valid email, and valid phone',
                            ),
                          ),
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
                                        RiderVehicle.suggestedCapacity(
                                          vehicleType,
                                        )
                                  : null,
                            )
                          : const RiderVehicle();
                      final vehicleError = vehicle.validate();
                      if (vehicleError != null) {
                        ScaffoldMessenger.of(
                          dialogContext,
                        ).showSnackBar(SnackBar(content: Text(vehicleError)));
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        setupEmail = await StaffService.instance.createRider(
                          name: name.text,
                          email: email.text,
                          phone: phone.text,
                          vehicleDetails: vehicle,
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      } on RiderProfileWriteFailure catch (error) {
                        setDialogState(() => saving = false);
                        if (!dialogContext.mounted) return;
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${error.message} The Auth account exists; retry saving its profile.',
                            ),
                            action: SnackBarAction(
                              label: 'Retry',
                              onPressed: () async {
                                setDialogState(() => saving = true);
                                try {
                                  setupEmail = await StaffService.instance
                                      .retryRiderProfileWrite(error);
                                  if (!dialogContext.mounted) return;
                                  Navigator.of(dialogContext).pop(true);
                                } catch (retryError) {
                                  if (!dialogContext.mounted) return;
                                  setDialogState(() => saving = false);
                                  ScaffoldMessenger.of(dialogContext)
                                      .showSnackBar(
                                        SnackBar(
                                          content: Text(retryError.toString()),
                                        ),
                                      );
                                }
                              },
                            ),
                          ),
                        );
                      } catch (error) {
                        setDialogState(() => saving = false);
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text(error.toString())),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Adding...' : 'Add rider'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    email.dispose();
    phone.dispose();
    vehicleLabel.dispose();
    plateNumber.dispose();
    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Setup email sent to ${setupEmail ?? 'the rider'}.'),
        ),
      );
    }
  }

  Widget _vehicleTypeSelector({
    required RiderVehicleType selected,
    required ValueChanged<RiderVehicleType> onSelected,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Vehicle type',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final type in RiderVehicleType.values)
            ChoiceChip(
              label: Text(type.label),
              selected: selected == type,
              onSelected: (_) => onSelected(type),
            ),
        ],
      ),
      const SizedBox(height: 12),
    ],
  );

  Widget _suggestionText(RiderVehicleType type) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Suggested for a ${type.label.toLowerCase()}: '
        '${RiderVehicle.suggestedCapacity(type)} containers',
      ),
    ),
  );

  IconData _vehicleIcon(RiderVehicleType? type) => switch (type) {
    RiderVehicleType.motorcycle => LucideIcons.motorbike,
    RiderVehicleType.tricycle => LucideIcons.busFront,
    RiderVehicleType.bicycle => LucideIcons.bike,
    RiderVehicleType.van => LucideIcons.van,
    RiderVehicleType.other || null => LucideIcons.carFront,
  };

  Future<void> _editRider(UserProfile rider) async {
    final name = TextEditingController(text: rider.name);
    final phone = TextEditingController(text: rider.phone);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit rider'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomTextField(label: 'Name', controller: name),
            const SizedBox(height: 8),
            CustomTextField(label: 'Phone', controller: phone),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await StaffService.instance.updateRider(
                  rider.uid,
                  name: name.text,
                  phone: phone.text,
                );
                if (context.mounted) Navigator.of(context).pop(true);
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(error.toString())));
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    phone.dispose();
    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Rider updated')));
    }
  }

  Future<void> _editVehicle(UserProfile rider) async {
    final existing = rider.riderVehicle;
    final description = TextEditingController(text: existing.label ?? '');
    final plate = TextEditingController(text: existing.plateNumber ?? '');
    var type = existing.type ?? RiderVehicleType.other;
    var setCapacity = existing.capacityGallons != null;
    var capacity = existing.capacityGallons;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit vehicle and capacity'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _vehicleTypeSelector(
                    selected: type,
                    onSelected: (value) => setDialogState(() => type = value),
                  ),
                  CustomTextField(
                    label: 'Vehicle description',
                    hint: 'For example, Honda XRM 125, blue',
                    controller: description,
                    maxLength: 60,
                  ),
                  const SizedBox(height: 8),
                  CustomTextField(
                    label: 'Plate number',
                    controller: plate,
                    maxLength: 12,
                  ),
                  const SizedBox(height: 8),
                  if (existing.capacityGallons == null)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Set capacity'),
                      value: setCapacity,
                      onChanged: (value) => setDialogState(() {
                        setCapacity = value ?? false;
                        if (setCapacity && capacity == null) {
                          capacity = RiderVehicle.suggestedCapacity(type);
                        } else if (!setCapacity &&
                            existing.capacityGallons == null) {
                          capacity = null;
                        }
                      }),
                    ),
                  if (setCapacity || existing.capacityGallons != null)
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Capacity (5-gallon containers)'),
                    ),
                  if (setCapacity || existing.capacityGallons != null)
                    QtyStepper(
                      value: capacity ?? RiderVehicle.suggestedCapacity(type),
                      min: 1,
                      max: 100,
                      onChanged: (value) =>
                          setDialogState(() => capacity = value),
                    ),
                  _suggestionText(type),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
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
                  ScaffoldMessenger.of(dialogContext)
                      .showSnackBar(SnackBar(content: Text(error)));
                  return;
                }
                try {
                  await StaffService.instance.updateRiderVehicle(
                    rider.uid,
                    vehicle,
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                } catch (error) {
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext)
                      .showSnackBar(SnackBar(content: Text(error.toString())));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    description.dispose();
    plate.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Vehicle details updated')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Staff management')),
      body: StreamBuilder<List<UserProfile>>(
        stream: StaffService.instance.riders(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load riders'),
                  TextButton(
                    onPressed: () => setState(() {}),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final riders = snapshot.data!.toList()
            ..sort((left, right) {
              if (widget.initialRiderUid == null) return 0;
              if (left.uid == widget.initialRiderUid) return -1;
              if (right.uid == widget.initialRiderUid) return 1;
              return 0;
            });
          if (riders.isEmpty) {
            return const Center(child: Text('No riders added yet.'));
          }
          return ListenableBuilder(
            listenable: AppStore.instance,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                for (final rider in riders)
                  Builder(
                    builder: (context) {
                      final vehicle = rider.riderVehicle;
                      final load = computeLoad(
                        rider,
                        AppStore.instance.orders,
                      );
                      return AppCard(
                      borderColor: rider.uid == widget.initialRiderUid
                          ? AppColors.primary
                          : AppColors.border,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rider.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text('${rider.email} · ${rider.phone}'),
                          Row(
                            children: [
                              Icon(_vehicleIcon(vehicle.type)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${vehicle.type?.label ?? 'Vehicle type not set'} · ${vehicle.label?.isNotEmpty == true ? vehicle.label : 'Description not set'}',
                                ),
                              ),
                            ],
                          ),
                          if ((vehicle.plateNumber ?? '').isNotEmpty)
                            Text('Plate: ${vehicle.plateNumber}'),
                          if ((rider.emergencyContactName ?? '').isNotEmpty)
                            Text(
                              'Emergency: ${rider.emergencyContactName} ${rider.emergencyContactPhone ?? ''}',
                            ),
                          if (vehicle.capacityGallons == null)
                            const StatusChip(
                              'Capacity not set',
                              tone: Tone.warning,
                            )
                          else
                            StatusChip(
                              'Carries up to ${vehicle.capacityGallons} containers',
                              tone: Tone.info,
                            ),
                          const SizedBox(height: 6),
                          Text('On the road: ${load.onTheRoad} containers'),
                          Text(
                            load.capacity == null
                                ? 'Next trip: ${load.nextTrip} · Capacity not set'
                                : 'Next trip: ${load.nextTrip} of ${load.capacity} containers',
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              StatusChip(
                                rider.active ? 'Active' : 'Inactive',
                                tone: rider.active
                                    ? Tone.success
                                    : Tone.neutral,
                              ),
                              const SizedBox(width: 8),
                              StatusChip(
                                rider.onDuty ? 'On duty' : 'Off duty',
                                tone: rider.onDuty
                                    ? Tone.success
                                    : Tone.neutral,
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => _editRider(rider),
                                child: const Text('Edit'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  try {
                                    await StaffService.instance.setActive(
                                      rider.uid,
                                      !rider.active,
                                    );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          rider.active
                                              ? 'Rider deactivated'
                                              : 'Rider activated',
                                        ),
                                      ),
                                    );
                                  } catch (error) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(error.toString())),
                                    );
                                  }
                                },
                                child: Text(
                                  rider.active ? 'Deactivate' : 'Activate',
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _editVehicle(rider),
                              icon: const Icon(LucideIcons.bike),
                              label: const Text('Edit vehicle and capacity'),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: rider.email.isEmpty
                                  ? null
                                  : () async {
                                      try {
                                        await StaffService.instance
                                            .resendSetupEmail(rider.email);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Setup email sent to ${rider.email}.',
                                            ),
                                          ),
                                        );
                                      } catch (error) {
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              SnackBar(
                                                content: Text(error.toString()),
                                              ),
                                            );
                                      }
                                    },
                              icon: const Icon(LucideIcons.mail),
                              label: const Text('Resend setup email'),
                            ),
                          ),
                        ],
                      ),
                    );
                    },
                  ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addRider,
        tooltip: 'Add rider',
        child: const Icon(LucideIcons.userRoundPlus),
      ),
    );
  }
}
