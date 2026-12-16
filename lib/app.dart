import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/constants/app_colors.dart';
import 'core/l10n/app_locale.dart';
import 'core/navigation/route_observer.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/floating_nav_bar.dart';
import 'core/widgets/passport_booklet_icon.dart';
import 'features/auth/auth_gate.dart';
import 'features/community/community_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/news/news_screen.dart';
import 'features/passport/passport_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/update/update_gate.dart';
import 'core/analytics/analytics_properties.dart';
import 'core/analytics/screen_usage.dart';
import 'features/notifications/push_service.dart';

class TablePassportApp extends StatelessWidget {
  const TablePassportApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mantelier',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.mantelier,
      navigatorKey: PushService.instance.navigatorKey,
      navigatorObservers: [appRouteObserver],
      // Day month year in every date picker: see app_locale.dart.
      locale: appLocale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      // AuthGate shows LoginScreen when there is no session,
      // and the tab scaffold when the user is authenticated.
      // UpdateGate sits above everything, the entrance included: a version
      // too old to work is stopped before sign-in too (20261101680000).
      home: const UpdateGate(child: AuthGate(child: _MainNavigation())),
    );
  }
}

// ── Tab scaffold ──────────────────────────────────────────────────────────────

class _MainNavigation extends StatefulWidget {
  const _MainNavigation();

  @override
  State<_MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<_MainNavigation> {
  int _index = 0;

  // Tabs are built the first time they are opened, not all at launch
  // (2026-12-16, the app was slow to load: every tab's requests started
  // together on the first frame and competed with Discover's). Once
  // opened, a tab stays alive in the IndexedStack as before, so its
  // scroll position and loaded data are kept.
  final Set<int> _opened = {0};

  static const _tabScreens = [
    AnalyticsScreen.explore,
    AnalyticsScreen.community,
    AnalyticsScreen.passport,
    AnalyticsScreen.news,
    AnalyticsScreen.profile,
  ];

  // The first tab counts as opened on launch, so explore screen_opened
  // doubles as an "app opened" signal.
  @override
  void initState() {
    super.initState();
    trackScreenOpened(_tabScreens[_index]);
  }

  void _selectTab(int i) {
    if (i != _index) trackScreenOpened(_tabScreens[i]);
    setState(() {
      _index = i;
      _opened.add(i);
    });
  }

  // Navigation & Information Architecture V2 — the long-term product
  // structure: five destinations answering five different user questions
  // (Explore "where can I go", Community "what are other people doing",
  // Passport "where have I been/want to go" — in the centre since
  // 2026-11-02, as the heart of the app — News "what's happening",
  // Profile "my identity and settings"). Community and News swapped
  // places on 2026-11-30 (product owner). Rankings and Wishlist are no
  // longer their own tabs — both are still fully intact, just re-homed as
  // pushed screens reachable from Passport's own quick-access row (see
  // passport_screen.dart). See docs/Architecture/
  // NAVIGATION_INFORMATION_ARCHITECTURE_V2.md for the full rationale and
  // migration map.
  static const _screens = [
    ExploreScreen(),
    CommunityScreen(),
    PassportScreen(),
    NewsScreen(),
    ProfileScreen(),
  ];

  static Widget _passportIcon(Color color, bool selected) =>
      PassportBookletIcon(
        color: color,
        selected: selected,
        cutoutColor: AppColors.forestGreen,
      );

  static const _destinations = [
    FloatingNavDestination(
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
      label: 'Discover',
    ),
    FloatingNavDestination(
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
      label: 'Community',
    ),
    // The centre of the bar, and of the app: its own booklet icon, not
    // Material's book (decided 2026-11-02).
    FloatingNavDestination(iconBuilder: _passportIcon, label: 'Passport'),
    FloatingNavDestination(
      icon: Icons.article_outlined,
      selectedIcon: Icons.article_rounded,
      label: 'News',
    ),
    FloatingNavDestination(
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // Every tab opens on deep green, so the status bar's time and battery
    // are light here — the same AnnotatedRegion the green pushed screens
    // (Friends, Private chefs, Guides) already use. Without it they took
    // the theme's dark default and sat nearly invisible on the green.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: _shell(),
    );
  }

  Widget _shell() {
    return Scaffold(
      backgroundColor: AppColors.background,
      // The floating pill (FloatingNavBar) sits in a Stack on top of the
      // tab body, not in Scaffold's own bottomNavigationBar slot — that
      // slot always reserves its own full-width layout band, which is
      // exactly the "docked block" shape this replaced. Stacking it over
      // the body instead means the body renders full-height behind it, and
      // every tab's own scrolling content is responsible for its own
      // bottom clearance via floatingNavClearance() (see
      // floating_nav_bar.dart) — audited across all ten scroll bodies this
      // pill can float over.
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            children: [
              for (var i = 0; i < _screens.length; i++)
                _opened.contains(i) ? _screens[i] : const SizedBox.shrink(),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FloatingNavBar(
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              destinations: _destinations,
            ),
          ),
        ],
      ),
    );
  }
}
