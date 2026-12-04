import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../explore/widgets/explore_discovery_cards.dart'
    show mantelierSelectionLabel;

/// The first-run walkthrough: three pages, one for each of the features
/// that make Mantelier what it is, shown to a new account before it is
/// asked anything about itself (product owner, 2026-12-04: "after people
/// make an account for the first time I don't want to immediately ask for
/// all their information to fill the passport. I first want to show them
/// 3 key features, the Passport, the Mantelier Selection and the events
/// section ... I think the passport makes us unique. So redo the
/// walkthrough and after that have people fill in their profile").
///
/// The Passport leads, with a real page of stamps from the lookbook
/// (`assets/welcome/passport_stamps.jpg`, cropped from
/// `site-next/public/lookbook/15_stamps.jpg`: a simulator screenshot of
/// the app itself, its venues invented for the lookbook, see
/// docs/Design/LOOKBOOK.md). Then our own Selection and the events, as
/// photograph cards: the free Unsplash photographs the lookbook uses for
/// its invented restaurants and evenings, graded alike with the login
/// photographs (sources in assets/welcome/CREDITS.md). No venue names or
/// dates anywhere but on the stamps.
///
/// [onDone] fires from both Skip and "Create my Passport": either way the
/// walkthrough is over, and what follows is the profile (ProfileSetupGate
/// for a new account, OnboardingGate's profile step otherwise). Copy
/// carries no dashes. Motion stays a whisper and stops when the system
/// asks for reduced motion.
class WelcomeFlow extends StatefulWidget {
  final VoidCallback onDone;

  /// The label on the last page's button; the walkthrough of a new
  /// account ends in making its Passport.
  final String doneLabel;

  const WelcomeFlow({
    super.key,
    required this.onDone,
    this.doneLabel = 'Create my Passport',
  });

  @override
  State<WelcomeFlow> createState() => _WelcomeFlowState();
}

class _WelcomeFlowState extends State<WelcomeFlow> {
  final _pageController = PageController();
  int _pageIndex = 0;

  static const _pageCount = 3;

  bool get _onLastPage => _pageIndex == _pageCount - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() => _pageController.nextPage(
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  const SizedBox(width: CsSpacing.xxl),
                  SvgPicture.asset(
                    'assets/branding/name-ivory.svg',
                    height: 16,
                    excludeFromSemantics: true,
                  ),
                  const Spacer(),
                  // Hidden on the last page: it has its own clear button.
                  if (!_onLastPage)
                    Padding(
                      padding: const EdgeInsets.only(right: CsSpacing.sm),
                      child: TextButton(
                        onPressed: widget.onDone,
                        child: Text(
                          'Skip',
                          style: CsTypography.bodyMedium.copyWith(
                            color: AppColors.secondaryOnDark,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _pageIndex = index),
                children: [
                  const _WelcomePage(
                    visual: _PassportPageVisual(),
                    eyebrow: 'PASSPORT',
                    title: 'A stamp for every table',
                    body:
                        'Every restaurant, stay and evening you record becomes '
                        'a stamp in your own Passport. Countries fill in and '
                        'the years add up. Private unless you choose to share.',
                  ),
                  const _WelcomePage(
                    visual: _SelectionVisual(),
                    eyebrow: 'MANTELIER SELECTION',
                    title: 'Chosen by us, one by one',
                    body:
                        "Beside MICHELIN, The World's 50 Best and Gault&Millau, "
                        'our own Selection: restaurants we choose one at a '
                        'time, for the cooking, the welcome and the evening '
                        'they give you.',
                  ),
                  _WelcomePage(
                    visual: _EveningsVisual(active: _pageIndex == 2),
                    eyebrow: 'EVENTS',
                    title: 'Some evenings only happen once',
                    body:
                        'Four hands dinners, guest chefs, winemaker nights and '
                        'galas across Europe. Mark Interested or Going, and '
                        'see which friends will be there.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.xxl,
                CsSpacing.base,
                CsSpacing.base,
                CsSpacing.base,
              ),
              child: _onLastPage
                  ? Padding(
                      padding: const EdgeInsets.only(right: CsSpacing.base),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: CsPrimaryButton(
                              label: widget.doneLabel,
                              onTap: widget.onDone,
                            ),
                          ),
                          const SizedBox(height: CsSpacing.md),
                          // The one line for venues in the guests' flow
                          // (product owner, 2026-11-25).
                          Text(
                            'Own a venue? You can claim it any time in Profile.',
                            textAlign: TextAlign.center,
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.secondaryOnDark,
                            ),
                          ),
                        ],
                      ),
                    )
                  : SizedBox(
                      height: 52,
                      child: Row(
                        children: [
                          _PageDots(count: _pageCount, index: _pageIndex),
                          const Spacer(),
                          TextButton(
                            onPressed: _next,
                            child: Text(
                              'Next',
                              style: CsTypography.bodyMedium.copyWith(
                                color: AppColors.ivory,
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
    ),
  );
}

bool _reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// One page: the picture takes whatever height the text leaves, the text
/// sits in a fixed rhythm below it so titles line up from page to page.
class _WelcomePage extends StatelessWidget {
  final Widget visual;
  final String eyebrow;
  final String title;
  final String body;

  const _WelcomePage({
    required this.visual,
    required this.eyebrow,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: visual),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.xxl,
          CsSpacing.xl,
          CsSpacing.xxl,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: CsTypography.eyebrow.copyWith(
                color: AppColors.secondaryOnDark,
                letterSpacing: 12 * 0.24,
              ),
            ),
            const SizedBox(height: CsSpacing.md),
            Text(
              title,
              style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
            ),
            const SizedBox(height: CsSpacing.md),
            Text(
              body,
              style: CsTypography.body.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

// ── 1 · Passport ─────────────────────────────────────────────────────────

/// A real page of stamps from the lookbook, laid on the green like a page
/// lifted out of the booklet, settling into place when it first appears.
class _PassportPageVisual extends StatefulWidget {
  const _PassportPageVisual();

  @override
  State<_PassportPageVisual> createState() => _PassportPageVisualState();
}

class _PassportPageVisualState extends State<_PassportPageVisual>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion(context)) {
      _settle.value = 1;
    } else if (_settle.value == 0 && !_settle.isAnimating) {
      _settle.forward();
    }
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'A Passport page with three stamps',
    image: true,
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The page keeps its own proportions (588 x 860) and fills the
          // height the text leaves, with room for the shadow.
          final h = math.min(
            constraints.maxHeight * 0.86,
            constraints.maxWidth * 0.78 * 860 / 588,
          );
          final w = h * 588 / 860;
          return Center(
            child: AnimatedBuilder(
              animation: _settle,
              builder: (context, child) {
                final t = Curves.easeOutCubic.transform(_settle.value);
                return Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, 18 * (1 - t)),
                    child: Transform.rotate(
                      angle: (-2.5 - 3 * (1 - t)) * math.pi / 180,
                      child: child,
                    ),
                  ),
                );
              },
              child: Container(
                width: w,
                height: h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 40,
                      offset: Offset(0, 20),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/welcome/passport_stamps.jpg',
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

// ── 2 · Mantelier Selection ──────────────────────────────────────────────

/// Three restaurant cards, the photographs behind the lookbook's invented
/// restaurants (docs/Design/LOOKBOOK.md), the front one with the
/// Selection's label as the app shows it, never gold. No names, no places:
/// quiet bars stand where those would be.
class _SelectionVisual extends StatelessWidget {
  const _SelectionVisual();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final side = math.min(w * 0.52, h * 0.62);
      final card = Size(side, side * 1.25);
      return ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: w * 0.06,
              top: h * 0.12,
              child: _TiltedCard(
                size: card,
                angle: -8,
                photo: 'assets/welcome/selection_2.jpg',
                award: const SizedBox(height: 12),
              ),
            ),
            Positioned(
              right: w * 0.06,
              top: h * 0.04,
              child: _TiltedCard(
                size: card,
                angle: 7,
                alignEnd: true,
                photo: 'assets/welcome/selection_3.jpg',
                award: const SizedBox(height: 12),
              ),
            ),
            Positioned(
              left: (w - card.width * 0.92) / 2,
              bottom: 0,
              child: _TiltedCard(
                size: card * 0.92,
                angle: 0,
                lifted: true,
                photo: 'assets/welcome/selection_1.jpg',
                award: Text(
                  mantelierSelectionLabel.toUpperCase(),
                  style: CsTypography.eyebrow.copyWith(
                    color: AppColors.ivory,
                    fontSize: 10,
                    letterSpacing: 10 * 0.16,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

// ── 3 · Events ─────────────────────────────────────────────────────────

class _EveningsVisual extends StatefulWidget {
  final bool active;
  const _EveningsVisual({required this.active});

  @override
  State<_EveningsVisual> createState() => _EveningsVisualState();
}

class _EveningsVisualState extends State<_EveningsVisual> {
  // Two evenings, the photographs behind the lookbook's four hands dinner
  // and game dinner (docs/Design/LOOKBOOK.md), dissolving into each other.
  static const _scenes = [
    'assets/welcome/event_1.jpg',
    'assets/welcome/event_2.jpg',
  ];

  Timer? _timer;
  int _scene = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _EveningsVisual oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  // Cross-fades only while the page is on screen, so the member always
  // lands on the first drawing and nothing ticks behind other pages.
  void _sync() {
    final run = widget.active && !_reduceMotion(context);
    if (run && _timer == null) {
      _timer = Timer.periodic(const Duration(milliseconds: 4200), (_) {
        setState(() => _scene = (_scene + 1) % _scenes.length);
      });
    } else if (!run) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final h = math.min(
          constraints.maxHeight * 0.84,
          constraints.maxWidth * 0.70 * 1.25,
        );
        final w = h * 0.8;
        return Stack(
          children: [
            Center(
              child: Transform.rotate(
                angle: 3 * math.pi / 180,
                child: _PhotoCard(
                  width: w,
                  height: h,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 1400),
                    child: Image.asset(
                      _scenes[_scene],
                      key: ValueKey(_scene),
                      width: w,
                      height: h,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: CsSpacing.xl,
              bottom: CsSpacing.base,
              child: Transform.rotate(
                angle: -2 * math.pi / 180,
                child: const _EventCardSketch(),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// A photograph as a card on the green: rounded, with a soft shadow.
class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.width,
    required this.height,
    required this.child,
  });

  final double width;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.darkGreen,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.hairlineOnGreen),
      boxShadow: const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 40,
          offset: Offset(0, 20),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// The shape of an event card, not a real one: its type and tag in the
/// app's own words, then quiet bars where a name and place would be.
class _EventCardSketch extends StatelessWidget {
  const _EventCardSketch();

  @override
  Widget build(BuildContext context) => Container(
    width: 220,
    padding: const EdgeInsets.all(CsSpacing.base),
    decoration: BoxDecoration(
      color: AppColors.darkGreen.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.hairlineOnGreen),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DINNER  ·  FOUR HANDS',
          style: CsTypography.eyebrow.copyWith(
            color: AppColors.secondaryOnDark,
            fontSize: 10,
            letterSpacing: 10 * 0.18,
          ),
        ),
        const SizedBox(height: CsSpacing.sm),
        const _Bar(width: 150, height: 9, alpha: 0.24),
        const SizedBox(height: 6),
        const _Bar(width: 100, height: 7, alpha: 0.12),
        const SizedBox(height: CsSpacing.md),
        Row(
          children: [
            const _FriendDot(color: AppColors.forestGreen),
            Transform.translate(
              offset: const Offset(-8, 0),
              child: const _FriendDot(color: AppColors.brandGreenLight),
            ),
            Text(
              'Friends going',
              style: CsTypography.metadata.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _FriendDot extends StatelessWidget {
  final Color color;
  const _FriendDot({required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: AppColors.darkGreen, width: 1.5),
    ),
  );
}

class _Bar extends StatelessWidget {
  final double width;
  final double height;
  final double alpha;
  const _Bar({required this.width, required this.height, required this.alpha});

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.ivory.withValues(alpha: alpha),
      borderRadius: BorderRadius.circular(height / 2),
    ),
  );
}

class _TiltedCard extends StatelessWidget {
  final Size size;
  final double angle;
  final String photo;
  final Widget award;
  final bool lifted;

  /// Puts the award and name bar on the right, for the card whose left
  /// side sits behind the front one.
  final bool alignEnd;

  const _TiltedCard({
    required this.size,
    required this.angle,
    required this.photo,
    required this.award,
    this.lifted = false,
    this.alignEnd = false,
  });

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle * math.pi / 180,
    child: Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: lifted ? AppColors.forestGreen : AppColors.darkGreen,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.hairlineOnGreen),
        boxShadow: lifted
            ? const [
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 40,
                  offset: Offset(0, 18),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Image.asset(
              photo,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(
              crossAxisAlignment: alignEnd
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                award,
                const SizedBox(height: CsSpacing.sm),
                _Bar(width: size.width * 0.6, height: 8, alpha: 0.22),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _PageDots extends StatelessWidget {
  final int count;
  final int index;
  const _PageDots({required this.count, required this.index});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == index
                  ? AppColors.ivory
                  : AppColors.secondaryOnDark.withValues(alpha: 0.5),
            ),
          ),
        ],
      ],
    ),
  );
}
