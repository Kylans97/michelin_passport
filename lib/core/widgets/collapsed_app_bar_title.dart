import 'package:flutter/material.dart';

/// A detail page's toolbar title that shows only once the hero has
/// scrolled away (2026-12-02): while the hero is open its own large name
/// is the one on screen, so the page never shows the name twice.
///
/// Reads the [FlexibleSpaceBarSettings] that [SliverAppBar] puts around
/// its whole app bar, title included. Outside a SliverAppBar (a plain
/// test pump) there are none, and the title simply shows.
class CollapsedAppBarTitle extends StatelessWidget {
  final Widget child;
  const CollapsedAppBarTitle({super.key, required this.child});

  /// How far the hero is still open, 1 fully open and 0 collapsed.
  static double openFraction(FlexibleSpaceBarSettings settings) {
    final range = settings.maxExtent - settings.minExtent;
    if (range <= 0) return 0;
    return ((settings.currentExtent - settings.minExtent) / range).clamp(
      0.0,
      1.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final visible = settings == null || openFraction(settings) < 0.12;
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: ExcludeSemantics(excluding: !visible, child: child),
    );
  }
}
