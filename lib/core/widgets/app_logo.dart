import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final box = size * 1.8;
    final radius = BorderRadius.circular(box * 0.25);
    return Container(
      width: box,
      height: box,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: box * 0.35,
            offset: Offset(0, box * 0.12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SvgPicture.asset(
          'assets/images/logo.svg',
          width: box,
          height: box,
        ),
      ),
    );
  }
}