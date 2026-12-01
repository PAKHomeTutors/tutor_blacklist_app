import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final double fontSize;
  const StatusBadge({super.key, required this.status, this.fontSize = 11});

  static Color colorFor(String s) => switch (s) {
        'Blacklisted' => AppColors.blacklisted,
        'Greylisted' => AppColors.greylisted,
        'Greenlisted' => AppColors.greenlisted,
        _ => AppColors.unverified,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(status,
          style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.w600)),
    );
  }
}