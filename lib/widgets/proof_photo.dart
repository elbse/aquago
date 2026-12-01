import 'dart:io';
import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../models/order.dart';
import '../services/order_repository.dart';

/// Shows the delivery photo with a time and place stamp.
/// Old sample orders have no photo, so a placeholder is drawn instead.
class ProofPhoto extends StatelessWidget {
  const ProofPhoto({
    super.key,
    required this.proof,
    required this.stamp,
    this.orderId,
    this.height = 140,
  });

  final DeliveryProof? proof;
  final String stamp;
  final String? orderId;
  final double height;

  @override
  Widget build(BuildContext context) {
    final path = proof?.photoPath;
    final file = path == null ? null : File(path);
    final hasPhoto = file != null && file.existsSync();
    final remotePhoto = !hasPhoto && proof?.hasPhoto == true && orderId != null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              Image.file(file, fit: BoxFit.cover)
            else if (remotePhoto)
              FutureBuilder<Uint8List?>(
                future: OrderRepository.instance.loadProofPhoto(orderId!),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _placeholder('Could not load delivery photo.');
                  }
                  final bytes = snapshot.data;
                  if (bytes != null) {
                    return Image.memory(bytes, fit: BoxFit.cover);
                  }
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _placeholder('Delivery photo unavailable.');
                },
              )
            else
              _placeholder('No delivery photo.'),
            Positioned(
              left: 8,
              bottom: 8,
              right: 8,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xB80F172A),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    stamp,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(String message) => Container(
    color: AppColors.primaryLight,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          LucideIcons.droplet,
          size: height * 0.3,
          color: AppColors.primary,
        ),
        Text(message, style: const TextStyle(fontSize: 12)),
      ],
    ),
  );
}
