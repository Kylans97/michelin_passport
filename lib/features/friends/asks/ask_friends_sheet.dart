import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/screen_usage.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_surface_context.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/country_picker_sheet.dart';
import '../../../core/widgets/cs_filter_chip.dart';
import '../../../core/widgets/cs_primary_button.dart';
import '../../../data/repositories/friend_asks_repository.dart';
import '../../../data/repositories/friendship_repository.dart';
import '../../../data/repositories/planned_trips_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../models/friendship.dart';
import '../../community/widgets/community_shared.dart'
    show CommunityAvatarCircle, initialsFor;
import '../../trips/widgets/city_picker_sheet.dart';

/// Ask your friends (20261102500000): one line, where if you like, what
/// kind of place, and who. Returns the new question's id, or null when the
/// sheet was closed without sending.
///
/// The place is optional on purpose (product owner, 2026-12-19: "Je kan ook
/// gewoon willen gaan eten en niet weten wat er leuk zou zijn"): an ask
/// without one is "anywhere".
Future<String?> showAskFriendsSheet(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const AskFriendsSheet(),
    );

class AskFriendsSheet extends StatefulWidget {
  /// Test seams; the defaults read Supabase.
  final Future<List<Friendship>> Function()? loadFriends;
  final Future<String> Function({
    required String question,
    String? cityId,
    String? countryCode,
    required String wants,
    required List<String> recipientIds,
    required bool allFriends,
  })?
  send;

  const AskFriendsSheet({super.key, this.loadFriends, this.send});

  @override
  State<AskFriendsSheet> createState() => _AskFriendsSheetState();
}

class _AskFriendsSheetState extends State<AskFriendsSheet> {
  final _questionCtrl = TextEditingController();
  late final Future<List<Friendship>> _friends =
      (widget.loadFriends ??
              FriendshipRepository(Supabase.instance.client).getFriends)()
          .catchError((_) => <Friendship>[]);

  String _wants = 'restaurant';
  bool _allFriends = true;
  final Set<String> _chosen = {};
  String? _countryCode;
  String? _countryName;
  CatalogueCity? _city;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  String get _placeLabel {
    if (_city != null) return _city!.name;
    if (_countryName != null) return 'Anywhere in $_countryName';
    return 'Anywhere';
  }

  Future<void> _choosePlace() async {
    final client = Supabase.instance.client;
    try {
      final countries = await ProfileRepository(client).getAllCountries();
      if (!mounted) return;
      final country = await showCountryPickerSheet(
        context,
        countries: countries,
        allowAll: true,
      );
      if (!mounted) return;
      if (country == null) {
        setState(() {
          _countryCode = null;
          _countryName = null;
          _city = null;
        });
        return;
      }
      final choice = await showTripCityPicker(
        context,
        countryLabel: country.name,
        cities: PlannedTripsRepository(client).loadCities(country.code),
      );
      if (choice == null || !mounted) return;
      setState(() {
        _countryCode = country.code;
        _countryName = country.name;
        _city = choice.city;
      });
    } catch (_) {
      // The place is optional; anywhere still works.
    }
  }

  Future<void> _send() async {
    final question = _questionCtrl.text.trim();
    if (question.isEmpty) {
      setState(() => _error = 'Write your question first.');
      return;
    }
    if (!_allFriends && _chosen.isEmpty) {
      setState(() => _error = 'Choose at least one friend.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final send =
          widget.send ??
          FriendAsksRepository(Supabase.instance.client).create;
      final id = await send(
        question: question,
        cityId: _city?.id,
        countryCode: _countryCode,
        wants: _wants,
        recipientIds: _chosen.toList(),
        allFriends: _allFriends,
      );
      trackFeatureUsed(AnalyticsEvent.friendAskCreated);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = friendAskErrorMessage(
          e,
          fallback: 'Could not send your question. Please try again.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    initialChildSize: 0.9,
    minChildSize: 0.5,
    maxChildSize: 0.95,
    expand: false,
    builder: (context, scrollController) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          10,
          CsSpacing.pageHorizontal,
          CsSpacing.xxl,
        ),
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairlineOnPaper,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: CsSpacing.md),
          Text(
            'Ask your friends',
            style: CsTypography.editorialTitle(
              size: 22,
            ).copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'They answer with places they know, each with a line of their own.',
            style: CsTypography.metadata.copyWith(color: AppColors.taupe),
          ),
          const SizedBox(height: CsSpacing.lg),
          TextField(
            controller: _questionCtrl,
            maxLength: 200,
            minLines: 2,
            maxLines: 4,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            style: CsTypography.editorialBody.copyWith(
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'Somewhere nice for dinner on Friday',
              hintStyle: CsTypography.editorialBody.copyWith(
                color: AppColors.taupe,
              ),
              filled: true,
              fillColor: AppColors.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: CsSpacing.md),
          _label('WHERE'),
          _PlaceRow(label: _placeLabel, onTap: _choosePlace),
          const SizedBox(height: CsSpacing.lg),
          _label('LOOKING FOR'),
          Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            children: [
              for (final (value, label) in const [
                ('restaurant', 'Restaurants'),
                ('hotel', 'Hotels'),
                ('both', 'Both'),
              ])
                CsFilterChip(
                  label: label,
                  selected: _wants == value,
                  surface: CsSurface.light,
                  onTap: () => setState(() => _wants = value),
                ),
            ],
          ),
          const SizedBox(height: CsSpacing.lg),
          _label('ASK'),
          Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            children: [
              CsFilterChip(
                label: 'All friends',
                selected: _allFriends,
                surface: CsSurface.light,
                onTap: () => setState(() => _allFriends = true),
              ),
              CsFilterChip(
                label: 'Choose friends',
                selected: !_allFriends,
                surface: CsSurface.light,
                onTap: () => setState(() => _allFriends = false),
              ),
            ],
          ),
          if (!_allFriends)
            FutureBuilder<List<Friendship>>(
              future: _friends,
              builder: (context, snap) {
                final friends = snap.data ?? const <Friendship>[];
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(CsSpacing.lg),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: AppColors.forestGreen,
                      ),
                    ),
                  );
                }
                if (friends.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: CsSpacing.md),
                    child: Text(
                      'Add friends first, then ask them.',
                      style: CsTypography.body.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    const SizedBox(height: CsSpacing.sm),
                    for (final f in friends)
                      CheckboxListTile(
                        value: _chosen.contains(f.friendId),
                        onChanged: (v) => setState(() {
                          if (v ?? false) {
                            _chosen.add(f.friendId);
                          } else {
                            _chosen.remove(f.friendId);
                          }
                        }),
                        contentPadding: EdgeInsets.zero,
                        activeColor: AppColors.forestGreen,
                        controlAffinity: ListTileControlAffinity.trailing,
                        secondary: CommunityAvatarCircle(
                          initials: initialsFor(f.label),
                          avatarUrl: f.avatarUrl,
                          size: 36,
                        ),
                        title: Text(
                          f.label,
                          style: CsTypography.bodyMedium.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          if (_error != null) ...[
            const SizedBox(height: CsSpacing.md),
            Text(
              _error!,
              style: CsTypography.metadata.copyWith(color: AppColors.error),
            ),
          ],
          const SizedBox(height: CsSpacing.lg),
          CsPrimaryButton(
            label: 'Send',
            surface: CsSurface.light,
            loading: _sending,
            onTap: _send,
          ),
          const SizedBox(height: CsSpacing.sm),
          Text(
            'Open for two weeks. The friends you ask also see each '
            "other's suggestions.",
            style: CsTypography.metadata.copyWith(color: AppColors.taupe),
          ),
        ],
      ),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: CsSpacing.sm),
    child: Text(
      text,
      style: CsTypography.editorialLabel().copyWith(color: AppColors.taupe),
    ),
  );
}

class _PlaceRow extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PlaceRow({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CsSpacing.md,
          vertical: 14,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.place_outlined,
              size: 18,
              color: AppColors.taupe,
            ),
            const SizedBox(width: CsSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: CsTypography.editorialBody.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              'Change',
              style: CsTypography.metadata.copyWith(
                color: AppColors.terracotta,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
