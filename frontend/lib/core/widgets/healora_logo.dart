import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

/// Official Healora SVG logo mark rendered via [SvgPicture.asset].
class HealoraEmblem extends StatelessWidget {
  const HealoraEmblem({
    super.key,
    this.size = 74,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  static const String assetPath = 'assets/icons/healora_logo.svg';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      semanticsLabel: 'Healora logo',
    );
  }
}

class HealoraBrandHeader extends StatelessWidget {
  const HealoraBrandHeader({
    super.key,
    this.boxed = true,
  });

  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final brandColor = isDark ? AppColors.secondary : AppColors.primary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (boxed)
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.all(6),
            child: const HealoraEmblem(size: 20, color: Colors.white),
          )
        else
          HealoraEmblem(size: 26, color: brandColor),
        const SizedBox(width: 8),
        Text(
          'healora',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
        ),
      ],
    );
  }
}
