import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/saved_address.dart';
import '../../core/utils/notification_dialog.dart';
import '../../services/address_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../widgets/app_card.dart';
import '../../widgets/address_editor_dialog.dart';
import '../../widgets/app_dialog.dart';

class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});
  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  Future<void> _addOrEdit({SavedAddress? existing}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AddressEditorDialog(uid: uid, existing: existing),
    );
    if (confirmed == true && mounted) {
      showNotification(
        context,
        existing == null ? 'Address added' : 'Address updated',
        title: 'Saved',
      );
    }
  }

  Future<void> _setDefault(String uid, SavedAddress address) async {
    if (address.isDefault) return;
    try {
      await AddressService.instance.setDefault(uid, address.id);
      if (!mounted) return;
      showNotification(
        context,
        'Orders now go to "${address.label}".',
        title: 'Delivery address changed',
      );
    } catch (error) {
      if (!mounted) return;
      showNotification(context, error.toString(), title: 'Could not change');
    }
  }

  Future<void> _delete(SavedAddress address) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete address?',
      message: '"${address.label}" will be removed from your saved addresses.',
      confirmLabel: 'Delete',
      tone: DialogTone.error,
      icon: LucideIcons.trash2,
      destructive: true,
    );
    if (!confirmed) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await AddressService.instance.delete(uid, address.id);
      if (!mounted) return;
      showNotification(context, 'Address deleted', title: 'Deleted');
    } catch (error) {
      if (!mounted) return;
      showNotification(context, error.toString(), title: 'Could not delete');
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved addresses')),
      body: uid == null
          ? const Center(child: Text('Sign in to view addresses'))
          : StreamBuilder<List<SavedAddress>>(
              stream: AddressService.instance.streamAddresses(uid),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Could not load addresses'),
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
                final addresses = snapshot.data!;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    if (addresses.isEmpty)
                      AppCard(
                        child: Text(
                          'No saved addresses yet.',
                          style: context.tBody,
                        ),
                      ),
                    for (final address in addresses)
                      AppCard(
                        onTap: () => _setDefault(uid, address),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(switch (address.label) {
                                'Home' => LucideIcons.house,
                                'Work' => LucideIcons.briefcase,
                                _ => LucideIcons.mapPin,
                              }, color: AppColors.primary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        address.label,
                                        style: context.tTitle,
                                      ),
                                      if (address.isDefault) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDCFCE7),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Text(
                                            'Default',
                                            style: context.tBody.copyWith(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.success,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    address.address,
                                    style: context.tBody.copyWith(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit',
                              onPressed: () => _addOrEdit(existing: address),
                              icon: const Icon(
                                LucideIcons.pencil,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              onPressed: () => _delete(address),
                              icon: const Icon(
                                LucideIcons.trash2,
                                size: 18,
                                color: AppColors.errorText,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
      floatingActionButton: uid == null
          ? null
          : FloatingActionButton(
              onPressed: () => _addOrEdit(),
              tooltip: 'Add address',
              child: const Icon(LucideIcons.plus),
            ),
    );
  }
}
