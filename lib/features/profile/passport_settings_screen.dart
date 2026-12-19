import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../data/repositories/profile_repository.dart';

/// Profile → Settings → Passport. One switch, "Restaurants only"
/// (`profiles.passport_restaurants_only`, 20261102490000; product owner,
/// 2026-12-19): by default every visit, stay, event, wine estate and
/// journey earns a stamp; switched on, only restaurant visits do. Friends
/// see your Passport with your setting.
///
/// Same shape as [PrivacySettingsScreen]: optional zero-argument seams for
/// tests, and non-optimistic, so the switch moves only once the write has
/// succeeded. Before the migration the load returns null and the screen
/// says the setting is not available yet rather than showing a switch that
/// cannot save.
class PassportSettingsScreen extends StatefulWidget {
  final Future<bool?> Function()? loadRestaurantsOnly;
  final Future<void> Function(bool value)? setRestaurantsOnly;

  const PassportSettingsScreen({
    super.key,
    this.loadRestaurantsOnly,
    this.setRestaurantsOnly,
  });

  @override
  State<PassportSettingsScreen> createState() => _PassportSettingsScreenState();
}

class _PassportSettingsScreenState extends State<PassportSettingsScreen> {
  bool _loading = true;
  bool _loadError = false;
  bool? _restaurantsOnly; // null after loading: not available yet.
  bool _saving = false;
  String? _saveError;

  static String get _uid => Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = false;
      _saveError = null;
    });
    try {
      final load =
          widget.loadRestaurantsOnly ??
          () => ProfileRepository(
            Supabase.instance.client,
          ).getPassportRestaurantsOnly(_uid);
      final value = await load();
      if (!mounted) return;
      setState(() {
        _restaurantsOnly = value;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = true;
      });
    }
  }

  Future<void> _toggle(bool next) async {
    if (_saving || _restaurantsOnly == null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final set =
          widget.setRestaurantsOnly ??
          (value) => ProfileRepository(
            Supabase.instance.client,
          ).setPassportRestaurantsOnly(userId: _uid, value: value);
      await set(next);
      if (!mounted) return;
      setState(() {
        _restaurantsOnly = next;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'Could not update. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.base,
              CsSpacing.sm,
              CsSpacing.base,
              0,
            ),
            child: const Align(
              alignment: Alignment.centerLeft,
              child: EditorialBackButton(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.lg,
              CsSpacing.pageHorizontal,
              CsSpacing.xl,
            ),
            child: Text(
              'Passport',
              style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.textOnDark,
                        strokeWidth: 1.5,
                      ),
                    )
                  : _loadError
                  ? _LoadError(onRetry: _load)
                  : _restaurantsOnly == null
                  ? Text(
                      'Every visit earns a stamp in your Passport.',
                      style: CsTypography.body.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Stamps for restaurants only',
                                    style: CsTypography.bodyMedium.copyWith(
                                      color: AppColors.textOnDark,
                                    ),
                                  ),
                                  const SizedBox(height: CsSpacing.xs),
                                  Text(
                                    'Every visit earns a stamp: restaurants, '
                                    'hotels, events, wine estates, trains '
                                    'and ships. Switch this on to keep '
                                    'stamps for restaurant visits only.',
                                    style: CsTypography.metadata.copyWith(
                                      color: AppColors.secondaryOnDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Nothing is deleted: every visit stays in '
                                    'your Passport lists. Friends see your '
                                    'Passport with this setting.',
                                    style: CsTypography.metadata.copyWith(
                                      color: AppColors.secondaryOnDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: CsSpacing.md),
                            Switch(
                              value: _restaurantsOnly!,
                              onChanged: _saving ? null : _toggle,
                              activeTrackColor: AppColors.forestGreen,
                              thumbColor: const WidgetStatePropertyAll(
                                Colors.white,
                              ),
                            ),
                          ],
                        ),
                        if (_saveError != null) ...[
                          const SizedBox(height: CsSpacing.sm),
                          Text(
                            _saveError!,
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  final VoidCallback onRetry;
  const _LoadError({required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.wifi_off_rounded,
          color: AppColors.secondaryOnDark,
          size: 32,
        ),
        const SizedBox(height: CsSpacing.base),
        Text(
          'Could not load your Passport settings',
          style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
        ),
        const SizedBox(height: CsSpacing.md),
        TextButton(
          onPressed: onRetry,
          child: Text(
            'Retry',
            style: CsTypography.bodyMedium.copyWith(color: AppColors.ivory),
          ),
        ),
      ],
    ),
  );
}
