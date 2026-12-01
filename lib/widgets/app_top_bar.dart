import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';

class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    this.greeting = 'Welcome back,',
    required this.title,
    required this.onBellTap,
    this.showUnreadBadge = false,
  });

  final String greeting;
  final String title;
  final VoidCallback onBellTap;
  final bool showUnreadBadge;

  @override
  Widget build(BuildContext context) {
    // Same gradient as the Profile tab header (#168BCE -> #68B4DF).
    final light = Color.alphaBlend(
      Colors.white.withAlpha(90),
      AppColors.primary,
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, light],
          ),
        ),
        child: Stack(
          children: [
            // Soft decorative circles
            Positioned(
              top: -50,
              right: -30,
              child: _Circle(size: 150, alpha: 30),
            ),
            Positioned(
              bottom: -40,
              left: -30,
              child: _Circle(size: 100, alpha: 20),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 22),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          greeting,
                          style: context.tBody.copyWith(
                            color: Colors.white.withAlpha(220),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tBig.copyWith(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Frosted round bell button
                  Material(
                    color: Colors.white.withAlpha(46),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Notifications',
                      onPressed: onBellTap,
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(
                            LucideIcons.bell,
                            color: Colors.white,
                          ),
                          if (showUnreadBadge)
                            Positioned(
                              top: 0,
                              right: 1,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: AppColors.error,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.size, required this.alpha});

  final double size;
  final int alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withAlpha(alpha),
      ),
    );
  }
}