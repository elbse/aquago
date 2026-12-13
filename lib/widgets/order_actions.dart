import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/navigation.dart';
import '../data/app_store.dart';
import '../models/dispatch_planner.dart';
import '../models/order.dart';
import '../models/order_lifecycle.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import '../services/staff_service.dart';
import 'status_chip.dart';
import 'app_dialog.dart';

class OrderActions extends StatefulWidget {
  const OrderActions({super.key, required this.order});

  final Order order;

  @override
  State<OrderActions> createState() => _OrderActionsState();
}

class _OrderActionsState extends State<OrderActions> {
  Order get order => widget.order;

  /// The status being applied, so its button can show progress.
  OrderStatus? _working;

  bool get _busy => _working != null;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final user = store.currentUserProfile;
    if (user == null || user.role != UserRole.owner) {
      return const SizedBox.shrink();
    }

    final allowed = OrderLifecycle.allowedNext(order: order, user: user);
    final canCancel = allowed.contains(OrderStatus.cancelled);
    final canAssign = OrderLifecycle.canAssignRider(order, user);
    final pending = order.status == OrderStatus.pending;

    // The main step forward: accept a new order, or start preparing it.
    final _ActionSpec? primary = allowed.contains(OrderStatus.accepted)
        ? _ActionSpec(
            label: 'Accept order',
            icon: LucideIcons.check,
            status: OrderStatus.accepted,
          )
        : allowed.contains(OrderStatus.preparing)
        ? _ActionSpec(
            label: 'Start preparing',
            icon: LucideIcons.packageCheck,
            status: OrderStatus.preparing,
          )
        : null;

    if (primary == null && !canCancel && !canAssign) {
      if (order.status == OrderStatus.outForDelivery) {
        return _OnTheWayNote(rider: order.rider);
      }
      return const SizedBox.shrink();
    }

    final hasRider = order.riderId != null;
    final cancelButton = canCancel
        ? _ActionButton(
            label: pending ? 'Reject' : 'Cancel',
            icon: pending ? LucideIcons.ban : LucideIcons.circleX,
            style: _ActionStyle.danger,
            loading: _working == OrderStatus.cancelled,
            onPressed: _busy ? null : _confirmCancel,
          )
        : null;
    final riderButton = canAssign
        ? _ActionButton(
            label: hasRider ? 'Change rider' : 'Assign rider',
            icon: hasRider ? LucideIcons.repeat : LucideIcons.userPlus,
            style: hasRider || primary != null
                ? _ActionStyle.outlined
                : _ActionStyle.filled,
            onPressed: _busy ? null : _pickRider,
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (primary != null)
          _ActionButton(
            label: primary.label,
            icon: primary.icon,
            style: _ActionStyle.filled,
            loading: _working == primary.status,
            onPressed: _busy ? null : () => _setStatus(primary.status),
          ),
        if (primary != null && (riderButton != null || cancelButton != null))
          const SizedBox(height: 8),
        if (riderButton != null || cancelButton != null)
          Row(
            children: [
              if (riderButton != null) Expanded(child: riderButton),
              if (riderButton != null && cancelButton != null)
                const SizedBox(width: 8),
              if (cancelButton != null)
                riderButton == null
                    ? Expanded(child: cancelButton)
                    : cancelButton,
            ],
          ),
      ],
    );
  }

  Future<void> _confirmCancel() async {
    final pending = order.status == OrderStatus.pending;
    final what = order.isPickup ? 'pickup' : 'order';
    final ok = await showConfirmDialog(
      context,
      title: pending ? 'Reject this $what?' : 'Cancel this $what?',
      message:
          '${order.id} for ${order.customerName} will be marked cancelled, '
          'and the customer will see it in their history. This cannot be '
          'undone.',
      confirmLabel: pending ? 'Reject $what' : 'Cancel $what',
      cancelLabel: 'Keep $what',
      tone: DialogTone.error,
      icon: pending ? LucideIcons.ban : LucideIcons.circleX,
      destructive: true,
    );
    if (ok && mounted) await _setStatus(OrderStatus.cancelled);
  }

  Future<void> _setStatus(OrderStatus status) async {
    if (_busy) return;
    setState(() => _working = status);
    try {
      await AppStore.instance.setStatus(order, status);
    } on LifecycleException catch (error) {
      if (mounted) showToast(context, error.message);
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  void _pickRider() {
    if (_busy) return;
    showRankedRiderPicker(context, order);
  }
}

class _ActionSpec {
  const _ActionSpec({
    required this.label,
    required this.icon,
    required this.status,
  });

  final String label;
  final IconData icon;
  final OrderStatus status;
}

class _OnTheWayNote extends StatelessWidget {
  const _OnTheWayNote({required this.rider});
  final String? rider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.truck, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              rider == null ? 'On the way.' : '$rider is on the way.',
              style: context.tBody.copyWith(color: AppColors.primaryDark),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showRankedRiderPicker(BuildContext context, Order order) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: StreamBuilder<List<UserProfile>>(
        stream: StaffService.instance.assignableRiders(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return SizedBox(
              height: 120,
              child: Center(
                child: Text('Could not load rider accounts: ${snapshot.error}'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return ListenableBuilder(
            listenable: AppStore.instance,
            builder: (context, _) {
              final orders = AppStore.instance.orders;
              final loads = snapshot.data!
                  .map((rider) => computeLoad(rider, orders))
                  .toList(growable: false);
              final suggestions = rankRiders(loads, order);
              if (suggestions.isEmpty) {
                return const SizedBox(
                  height: 120,
                  child: Center(child: Text('No active rider accounts found.')),
                );
              }
              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.78,
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: Text('Assign a rider', style: sheetContext.tBig),
                    ),
                    for (final suggestion in suggestions)
                      _RiderSuggestionTile(
                        suggestion: suggestion,
                        onTap: () async {
                          final assigned = await assignRiderWithConfirmation(
                            context: sheetContext,
                            order: order,
                            suggestion: suggestion,
                          );
                          if (assigned && sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

Future<bool> assignRiderWithConfirmation({
  required BuildContext context,
  required Order order,
  required RiderSuggestion suggestion,
}) async {
  final load = suggestion.load;
  final warnings = <String>[];
  if (suggestion.fit == AssignFit.overCapacity ||
      suggestion.fit == AssignFit.orderBiggerThanVehicle) {
    warnings.add(
      'This would make ${load.nextTrip + order.quantity} of ${load.capacity} containers on the next trip. Assign anyway?',
    );
  }
  if (!load.onDuty) {
    warnings.add('This rider is off duty. Assign anyway?');
  }
  if (warnings.isNotEmpty) {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Assign anyway?',
      message: warnings.join('\n\n'),
      confirmLabel: 'Assign',
    );
    if (!confirmed || !context.mounted) return false;
  }

  try {
    await AppStore.instance.assignRider(order, load.riderId);
    return context.mounted;
  } on LifecycleException catch (error) {
    if (context.mounted) showToast(context, error.message);
  } catch (error) {
    if (context.mounted) {
      showToast(context, 'Could not assign rider: $error');
    }
  }
  return false;
}

class _RiderSuggestionTile extends StatelessWidget {
  const _RiderSuggestionTile({required this.suggestion, required this.onTap});

  final RiderSuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final load = suggestion.load;
    final capacity = load.capacity;
    final fitTone = switch (suggestion.fit) {
      AssignFit.fits => Tone.success,
      AssignFit.overCapacity ||
      AssignFit.orderBiggerThanVehicle => Tone.warning,
      AssignFit.capacityNotSet => Tone.neutral,
    };
    final fitLabel = switch (suggestion.fit) {
      AssignFit.fits => 'Fits',
      AssignFit.overCapacity => 'Over capacity',
      AssignFit.capacityNotSet => 'Capacity not set',
      AssignFit.orderBiggerThanVehicle => 'Order too large',
    };
    final vehicleLabel = switch (load.vehicleType) {
      'motorcycle' => 'Motorcycle',
      'tricycle' => 'Tricycle',
      'bicycle' => 'Bicycle',
      'van' => 'Van',
      'other' => 'Other',
      _ => 'Vehicle not set',
    };
    final progress = capacity == null
        ? 0.0
        : (load.nextTrip / capacity).clamp(0.0, 1.0).toDouble();

    return Card(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _vehicleIcon(load.vehicleType),
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(load.riderName, style: context.tTitle),
                        Text(vehicleLabel, style: context.tBody),
                      ],
                    ),
                  ),
                  if (suggestion.isSuggested)
                    const StatusChip('Suggested', tone: Tone.info),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusChip(
                    load.onDuty ? 'On duty' : 'Off duty',
                    tone: load.onDuty ? Tone.success : Tone.neutral,
                  ),
                  StatusChip(fitLabel, tone: fitTone),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 4),
              Text(
                capacity == null
                    ? '${load.nextTrip} containers on next trip · Capacity not set'
                    : '${load.nextTrip} of $capacity containers loaded',
                style: context.tBody,
              ),
              Text('On the road: ${load.onTheRoad}', style: context.tBody),
              Text(suggestion.reason, style: context.tBody),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _vehicleIcon(String? type) => switch (type) {
  'motorcycle' => LucideIcons.motorbike,
  'tricycle' => LucideIcons.busFront,
  'bicycle' => LucideIcons.bike,
  'van' => LucideIcons.truck,
  _ => LucideIcons.carFront,
};

class CustomerCancelOrderButton extends StatefulWidget {
  const CustomerCancelOrderButton({super.key, required this.order});

  final Order order;

  @override
  State<CustomerCancelOrderButton> createState() =>
      _CustomerCancelOrderButtonState();
}

class _CustomerCancelOrderButtonState extends State<CustomerCancelOrderButton> {
  bool _working = false;
  Order get order => widget.order;

  @override
  Widget build(BuildContext context) {
    final user = AppStore.instance.currentUserProfile;
    if (user == null ||
        !OrderLifecycle.allowedNext(
          order: order,
          user: user,
        ).contains(OrderStatus.cancelled)) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: _ActionButton(
        label: order.isPickup ? 'Cancel pickup' : 'Cancel order',
        icon: LucideIcons.circleX,
        style: _ActionStyle.danger,
        loading: _working,
        onPressed: _working ? null : _cancel,
      ),
    );
  }

  Future<void> _cancel() async {
    final what = order.isPickup ? 'pickup' : 'order';
    final ok = await showConfirmDialog(
      context,
      title: 'Cancel this $what?',
      message:
          'The station will stop working on ${order.id}. You can place a '
          'new $what anytime.',
      confirmLabel: 'Cancel $what',
      cancelLabel: 'Keep $what',
      tone: DialogTone.error,
      icon: LucideIcons.circleX,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _working = true);
    try {
      await AppStore.instance.cancelOrder(widget.order);
    } on LifecycleException catch (error) {
      if (mounted) showToast(context, error.message);
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }
}

enum _ActionStyle { filled, outlined, danger }

/// One order action: icon + label, 46 px tall, with a spinner while working.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.style,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final IconData icon;
  final _ActionStyle style;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const size = Size(0, 46);
    const padding = EdgeInsets.symmetric(horizontal: 16);
    final textStyle = GoogleFonts.poppins(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    final foreground = switch (style) {
      _ActionStyle.filled => Colors.white,
      _ActionStyle.outlined => AppColors.primary,
      _ActionStyle.danger => AppColors.errorText,
    };
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        else
          Icon(icon, size: 18),
        const SizedBox(width: 8),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    );

    return switch (style) {
      _ActionStyle.filled => FilledButton(
        onPressed: loading ? () {} : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white,
          minimumSize: size,
          padding: padding,
          shape: shape,
          textStyle: textStyle,
        ),
        child: child,
      ),
      _ActionStyle.outlined => OutlinedButton(
        onPressed: loading ? () {} : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          backgroundColor: AppColors.primaryLight,
          side: const BorderSide(color: Color(0xFFBFE3F5)),
          minimumSize: size,
          padding: padding,
          shape: shape,
          textStyle: textStyle,
        ),
        child: child,
      ),
      _ActionStyle.danger => OutlinedButton(
        onPressed: loading ? () {} : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.errorText,
          backgroundColor: const Color(0xFFFEF2F2),
          side: const BorderSide(color: Color(0xFFFECACA)),
          minimumSize: size,
          padding: padding,
          shape: shape,
          textStyle: textStyle,
        ),
        child: child,
      ),
    };
  }
}
