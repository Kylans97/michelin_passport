import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/cs_typography.dart';

/// A section heading on the detail pages (event, restaurant, hotel), in
/// sentence case and the serif (2026-12-02): the pages used to stack an
/// uppercase label above every block (ABOUT, AT THIS EVENT, YOUR VISITS,
/// PRACTICAL INFORMATION and more), which DESIGN.md asks us not to do.
TextStyle get detailSectionHeadingStyle => CsTypography.placeTitle.copyWith(
  color: AppColors.forestGreen,
  fontSize: 19,
);

class DetailSectionHeading extends StatelessWidget {
  final String text;
  const DetailSectionHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: detailSectionHeadingStyle);
}
