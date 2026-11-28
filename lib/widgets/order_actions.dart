import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/navigation.dart';
import '../data/app_store.dart';
import '../models/order.dart';
import '../models/order_lifecycle.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import '../services/user_service.dart';

class OrderActions extends StatefulWidget {
  const OrderActions({super.key, required this.order});

  final Order order;

  @override
  State<OrderActions> createState() => _OrderActionsState();
}

class _OrderActionsState extends State<OrderActions> {
  Order get order => widget.order;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final user = store.currentUserProfile;
    if (user == null || user.role != UserRole.owner) {
      return const SizedBox.shrink();
    }

    final allowed = OrderLifecycle.allowedNext(order: order, user: user);
    final actions = <Widget>[];
    if (allowed.contains(OrderStatus.cancelled)) {
      actions.add(
        _SmallButton(
          label: order.status == OrderStatus.pending
              ? 'Reject'
              : 'Cancel order',
          danger: true,
          onPressed: () => _setStatus(OrderStatus.cancelled),
        ),
      );
    }
    if (allowed.contains(OrderStatus.accepted)) {
      actions.add(
        _SmallButton(
          label: 'Accept',
          filled: true,
          onPressed: () => _setStatus(OrderStatus.accepted),
        ),
      );
    }
    if (allowed.contains(OrderStatus.preparing)) {
      actions.add(
        _SmallButton(
          label: 'Start preparing',
          filled: true,
          onPressed: () => _setStatus(OrderStatus.preparing),
        ),
      );
    }
    if (OrderLifecycle.canAssignRider(order, user)) {
      actions.add(
        _SmallButton(
          label: order.riderId == null ? 'Assign rider' : 'Change rider',
          icon: Icons.person_add_alt_1_rounded,
          onPressed: _pickRider,
        ),
      );
    }

    if (actions.isNotEmpty) {
      return Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: actions,
      );
    }
    if (order.status == OrderStatus.outForDelivery) {
      return Text('Rider: ${order.rider}. On the way.', style: context.tBody);
    }
    return const SizedBox.shrink();
  }

  void _setStatus(OrderStatus status) {
    try {
      AppStore.instance.setStatus(order, status);
    } on LifecycleException catch (error) {
      showToast(context, error.message);
    }
  }

  void _pickRider() {
    final ridersFuture = UserService.instance.getRiders();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: FutureBuilder<List<UserProfile>>(
          future: ridersFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return SizedBox(
                height: 120,
                child: Center(
                  child: Text(
                    'Could not load rider accounts: ${snapshot.error}',
                  ),
                ),
              );
            }
            final riders = snapshot.data ?? const <UserProfile>[];
            if (riders.isEmpty) {
              return const SizedBox(
                height: 120,
                child: Center(child: Text('No rider accounts found.')),
              );
            }
            return ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('Assign a rider', style: sheetContext.tBig),
                ),
                for (final rider in riders)
                  ListTile(
                    leading: const Icon(
                      Icons.two_wheeler_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(rider.name, style: sheetContext.tTitle),
                    onTap: () => _assignRider(rider, sheetContext),
                  ),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _assignRider(
    UserProfile rider,
    BuildContext sheetContext,
  ) async {
    try {
      await AppStore.instance.assignRider(order, rider.uid);
      if (!mounted || !sheetContext.mounted) return;
      Navigator.of(sheetContext).pop();
    } on LifecycleException catch (error) {
      if (!mounted) return;
      showToast(context, error.message);
    } catch (error) {
      if (!mounted) return;
      showToast(context, 'Could not assign rider: $error');
    }
  }
}

class CustomerCancelOrderButton extends StatelessWidget {
  const CustomerCancelOrderButton({super.key, required this.order});

  final Order order;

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

    return Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton.icon(
        onPressed: () {
          try {
            AppStore.instance.cancelOrder(order);
          } on LifecycleException catch (error) {
            showToast(context, error.message);
          }
        },
        icon: const Icon(Icons.cancel_outlined, size: 18),
        label: const Text('Cancel order'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.danger = false,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final bool filled;
  final bool danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.error : AppColors.primary;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    const size = Size(0, 38);
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 6)],
        Text(label),
      ],
    );

    return filled
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: color,
              minimumSize: size,
              shape: shape,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: child,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              minimumSize: size,
              shape: shape,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: child,
          );
  }
}
