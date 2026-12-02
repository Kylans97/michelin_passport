import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_typography.dart';

/// A section heading on Event Detail, in sentence case and the serif
/// (2026-12-02): the page used to stack an uppercase label above every
/// block (ABOUT, AT THIS EVENT, HOTELS, WINE ESTATES, LOCATION), which
/// DESIGN.md asks us not to do.
TextStyle get eventSectionHeadingStyle => CsTypography.placeTitle.copyWith(
  color: AppColors.forestGreen,
  fontSize: 19,
);

class EventSectionHeading extends StatelessWidget {
  final String text;
  const EventSectionHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: eventSectionHeadingStyle);
}
