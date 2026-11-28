import 'dart:io';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/order.dart';

/// Shows the delivery photo with a time and place stamp.
/// Old sample orders have no photo, so a placeholder is drawn instead.
class ProofPhoto extends StatelessWidget {
  const ProofPhoto({
    super.key,
    required this.proof,
    required this.stamp,
    this.height = 140,
  });

  final DeliveryProof? proof;
  final String stamp;
  final double height;

  @override
  Widget build(BuildContext context) {
    final path = proof?.photoPath;
    final file = path == null ? null : File(path);
    final hasPhoto = file != null && file.existsSync();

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
            else
              Container(
                color: AppColors.primaryLight,
                child: Icon(
                  Icons.water_drop_rounded,
                  size: height * 0.4,
                  color: AppColors.primary,
                ),
              ),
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
}
