import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/cs_text_field.dart';
import '../../data/repositories/member_social_repository.dart';
import '../guides/widgets/guide_cuisine_filter.dart'
    show loadGuideCuisineCatalogue;
import '../profile/change_avatar_sheet.dart';
import '../profile/profile_screen.dart' show ProfileKeyChips;

/// What the profile step saves; tests pass their own.
typedef WelcomeDetailsSaver =
    Future<void> Function({
      String? livesIn,
      required List<String> interests,
      required List<String> cuisineFamilies,
    });

/// The step after the welcome pages (product owner, 2026-12-01): a photo,
/// where you live, your interests and the cuisines you love, each with
/// what it does for you. On 2026-12-01 only the country, asked at sign-up,
/// was filled in by most members (44 of 64); 6 had a photo. Everything is
/// optional and "Skip for now" is always there.
class WelcomeProfileStep extends StatefulWidget {
  final String userId;
  final String? firstName;
  final VoidCallback onDone;

  /// Test seams.
  final WelcomeDetailsSaver? save;
  final Future<Map<String, String>> Function()? loadCuisineNames;
  final Future<bool?> Function(BuildContext context)? pickPhoto;

  const WelcomeProfileStep({
    super.key,
    required this.userId,
    required this.onDone,
    this.firstName,
    this.save,
    this.loadCuisineNames,
    this.pickPhoto,
  });

  @override
  State<WelcomeProfileStep> createState() => _WelcomeProfileStepState();
}

class _WelcomeProfileStepState extends State<WelcomeProfileStep> {
  final _livesInCtrl = TextEditingController();
  Set<String> _interests = {};
  Set<String> _cuisines = {};
  Map<String, String> _cuisineNames = const {};
  bool _photoAdded = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final load =
        widget.loadCuisineNames ??
        () async => {
          for (final f in await loadGuideCuisineCatalogue()) f.slug: f.name,
        };
    load()
        .then((names) {
          if (mounted) setState(() => _cuisineNames = names);
        })
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    _livesInCtrl.dispose();
    super.dispose();
  }

  bool get _hasAnything =>
      _livesInCtrl.text.trim().isNotEmpty ||
      _interests.isNotEmpty ||
      _cuisines.isNotEmpty;

  Future<void> _addPhoto() async {
    final pick =
        widget.pickPhoto ??
        (context) => ChangeAvatarSheet.show(
          context,
          userId: widget.userId,
          currentAvatarPath: null,
        );
    final changed = await pick(context);
    if (changed == true && mounted) setState(() => _photoAdded = true);
  }

  Future<void> _continue() async {
    if (!_hasAnything) {
      widget.onDone();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final save =
        widget.save ??
        ({
          String? livesIn,
          required List<String> interests,
          required List<String> cuisineFamilies,
        }) => MemberSocialRepository(Supabase.instance.client)
            .setMyWelcomeDetails(
              widget.userId,
              livesIn: livesIn,
              interests: interests,
              cuisineFamilies: cuisineFamilies,
            );
    try {
      await save(
        livesIn: _livesInCtrl.text.trim(),
        interests: [
          for (final k in memberInterestLabels.keys)
            if (_interests.contains(k)) k,
        ],
        cuisineFamilies: [
          for (final slug in _cuisineNames.keys)
            if (_cuisines.contains(slug)) slug,
        ],
      );
      if (mounted) widget.onDone();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = "That didn't save. Try again, or skip for now.";
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: SafeArea(
      child: Column(
        children: [
          SizedBox(
            height: 48,
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: CsSpacing.sm),
                child: TextButton(
                  onPressed: _saving ? null : widget.onDone,
                  child: Text(
                    'Skip for now',
                    style: CsTypography.bodyMedium.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.sm,
                CsSpacing.pageHorizontal,
                CsSpacing.xl,
              ),
              children: [
                Text(
                  'YOUR PASSPORT',
                  style: CsTypography.eyebrow.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
                const SizedBox(height: CsSpacing.sm),
                Text(
                  'Make it yours',
                  style: CsTypography.screenTitle.copyWith(
                    color: AppColors.ivory,
                  ),
                ),
                const SizedBox(height: CsSpacing.sm),
                Text(
                  'A few details, so friends recognise you and Mantelier '
                  'suggests the right places. All optional.',
                  style: CsTypography.body.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
                const SizedBox(height: CsSpacing.xl),
                _PhotoRow(
                  initial: widget.firstName,
                  added: _photoAdded,
                  onTap: _saving ? null : _addPhoto,
                ),
                const SizedBox(height: CsSpacing.xl),
                CsTextField(
                  label: 'Lives in',
                  controller: _livesInCtrl,
                  hintText: 'Amsterdam',
                  textCapitalization: TextCapitalization.words,
                  maxLength: memberLivesInMaxLength,
                ),
                Text(
                  'Shown on your profile, so friends know where you are based.',
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
                const SizedBox(height: CsSpacing.xl),
                ProfileKeyChips(
                  label: 'Interests',
                  labels: memberInterestLabels,
                  selected: _interests,
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _interests = v),
                ),
                const SizedBox(height: 6),
                Text(
                  "We'll suggest places that fit them in For you.",
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
                if (_cuisineNames.isNotEmpty) ...[
                  const SizedBox(height: CsSpacing.xl),
                  ProfileKeyChips(
                    label: 'Cuisines you love',
                    labels: _cuisineNames,
                    selected: _cuisines,
                    onChanged: _saving
                        ? null
                        : (v) => setState(() => _cuisines = v),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Places in these cuisines come first in For you.',
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                ],
                if (_error case final error?) ...[
                  const SizedBox(height: CsSpacing.lg),
                  Text(
                    error,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.ivory,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.sm,
              CsSpacing.pageHorizontal,
              CsSpacing.base,
            ),
            child: SizedBox(
              width: double.infinity,
              child: CsPrimaryButton(
                label: _saving ? 'Saving…' : 'Continue',
                onTap: _saving ? null : _continue,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The photo: a large round placeholder with the member's initial, and
/// what a photo is for.
class _PhotoRow extends StatelessWidget {
  final String? initial;
  final bool added;
  final VoidCallback? onTap;

  const _PhotoRow({required this.initial, required this.added, this.onTap});

  @override
  Widget build(BuildContext context) {
    final letter = (initial?.trim().isNotEmpty ?? false)
        ? initial!.trim()[0].toUpperCase()
        : 'M';
    return Row(
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.forestGreen,
              border: Border.all(color: AppColors.subtleBorderDark),
            ),
            alignment: Alignment.center,
            child: added
                ? const Icon(
                    Icons.check_rounded,
                    color: AppColors.ivory,
                    size: 36,
                  )
                : Text(
                    letter,
                    style: CsTypography.screenTitle.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: CsSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.ivory,
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                ),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(
                  added ? 'Photo added' : 'Add a photo',
                  style: CsTypography.bodyMedium.copyWith(
                    color: AppColors.ivory,
                  ),
                ),
              ),
              Text(
                'So friends recognise you when you send a request.',
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
