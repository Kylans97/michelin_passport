import 'package:flutter/material.dart';
import '../../../core/widgets/light_list_row.dart';
import '../../../models/private_chef_education.dart';

/// One education item in Chef Detail's BACKGROUND section — institution
/// primary, program secondary, optional period. Deliberately never
/// tappable (no canonical "institution" domain exists or is planned —
/// see the education migration's own header comment) and deliberately
/// carries no recognition/stars of any kind, unlike the restaurant
/// variant of a Background item ([PrivateChefProvenanceRow]).
class PrivateChefEducationRow extends StatelessWidget {
  final PrivateChefEducation education;

  const PrivateChefEducationRow({super.key, required this.education});

  // A row without a picture or chevron (2026-12-02), under the same
  // hairline as the restaurants above it.
  @override
  Widget build(BuildContext context) {
    final period = (education.periodText ?? '').trim();
    return LightListRow(
      title: education.institution,
      detail: [
        education.program,
        if (period.isNotEmpty) period,
      ].where((s) => s.trim().isNotEmpty).join(' · '),
    );
  }
}
