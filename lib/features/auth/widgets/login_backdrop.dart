import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// The living backdrop of the login screen: three photographs of an evening
/// with friends over wine and food, each drifting slowly closer and then
/// dissolving into the next (product owner, 2026-12-04: "a feeling on that
/// login page where users know that the app is about connecting with
/// friends over wine and food ... it has to come alive"). Stock photographs
/// from Unsplash; sources in assets/login/CREDITS.md.
///
/// The deep green veil keeps the wordmark and the buttons legible on every
/// frame and ties the photographs to the brand. With Reduce Motion on, the
/// first photograph simply stands still.
class LoginBackdrop extends StatefulWidget {
  const LoginBackdrop({super.key});

  /// The photographs in the order they play: the first pour, hands across
  /// the table, the table set and waiting. Three, all candlelit and
  /// without faces, graded alike so they read as one evening.
  static const photos = [
    'assets/login/01_pour.jpg',
    'assets/login/02_table_hands.jpg',
    'assets/login/03_set_table.jpg',
  ];

  /// How long each photograph holds, its dissolve into the next included.
  static const hold = Duration(seconds: 7);

  /// How long one photograph dissolves into the next.
  static const dissolve = Duration(milliseconds: 1800);

  /// False keeps every backdrop still. Set by test/flutter_test_config.dart
  /// so `pumpAndSettle` in the auth tests isn't held up by a loop that by
  /// design never settles; the backdrop's own test turns it back on.
  static bool motion = true;

  @override
  State<LoginBackdrop> createState() => _LoginBackdropState();
}

class _LoginBackdropState extends State<LoginBackdrop>
    with SingleTickerProviderStateMixin {
  static final _count = LoginBackdrop.photos.length;

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: LoginBackdrop.hold * _count,
  );

  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      for (final path in LoginBackdrop.photos) {
        precacheImage(AssetImage(path), context).ignore();
      }
    }
    final still =
        !LoginBackdrop.motion ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (still) {
      _clock
        ..stop()
        ..value = 0;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.darkGreen),
        AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => _frame(_clock.value),
        ),
        const _Veil(),
      ],
    ),
  );

  /// The photographs on screen at [t] (0 to 1 over the whole loop): the
  /// current one, and in the last [LoginBackdrop.dissolve] of its hold the
  /// next one fading in over it.
  Widget _frame(double t) {
    final position = t * _count;
    final index = position.floor() % _count;
    final within = position - position.floor(); // 0..1 through this hold
    final holdMs = LoginBackdrop.hold.inMilliseconds;
    final fadeShare = LoginBackdrop.dissolve.inMilliseconds / holdMs;
    final fadeStart = 1 - fadeShare;
    final fade = within <= fadeStart
        ? 0.0
        : Curves.easeInOut.transform((within - fadeStart) / fadeShare);
    final next = (index + 1) % _count;
    // Each photograph drifts across its dissolve in, its hold and its
    // dissolve out, one unbroken move: the incoming one starts drifting as
    // it appears and carries on from exactly there when it takes over.
    final span = 1 + fadeShare;
    return Stack(
      fit: StackFit.expand,
      children: [
        _Photo(index: index, progress: (within + fadeShare) / span),
        if (fade > 0)
          Opacity(
            opacity: fade,
            child: _Photo(index: next, progress: (within - fadeStart) / span),
          ),
      ],
    );
  }
}

/// One photograph drifting slowly closer. Even photographs drift up and to
/// the left, odd ones down and to the right, so consecutive photographs
/// never move the same way.
class _Photo extends StatelessWidget {
  const _Photo({required this.index, required this.progress});

  final int index;

  /// 0 to 1 through this photograph's hold.
  final double progress;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    final scale = 1.04 + 0.08 * p;
    final sign = index.isEven ? -1.0 : 1.0;
    return ClipRect(
      child: Transform.scale(
        scale: scale,
        alignment: Alignment(0.35 * sign, 0.25 * sign),
        child: Image.asset(
          LoginBackdrop.photos[index],
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

/// Deep green over the photographs: light at the top behind the wordmark,
/// clear through the middle where the evening shows, and nearly solid at
/// the foot where the buttons sit.
class _Veil extends StatelessWidget {
  const _Veil();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.darkGreen.withValues(alpha: 0.80),
          AppColors.darkGreen.withValues(alpha: 0.64),
          AppColors.deepGreen.withValues(alpha: 0.30),
          AppColors.darkGreen.withValues(alpha: 0.80),
          AppColors.darkGreen.withValues(alpha: 0.97),
        ],
        stops: const [0, 0.27, 0.44, 0.62, 1],
      ),
    ),
  );
}
