import '../groups/share_to_group_sheet.dart';
import '../../models/group.dart' show GroupShareKind, GroupShareTarget;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/venue_score_strip.dart';
import '../../core/widgets/star_row.dart';
import '../../data/repositories/invite_link_repository.dart';
import '../../data/repositories/visited_repository.dart';
import '../../models/invite_link.dart';
import '../../models/restaurant.dart';
import '../../models/passport_venue.dart';
import '../../models/visit.dart';
import '../passport/widgets/add_visit_flow.dart';
import '../invites/share_invite_sheet.dart';
import '../photos/widgets/visit_photos_section.dart';
import 'widgets/visit_wines.dart';
import '../restaurants/restaurant_detail_screen.dart';
import '../../core/theme/cs_fonts.dart';
import '../../data/repositories/visit_companion_repository.dart';
import 'widgets/visit_companions_field.dart';
import '../../data/repositories/chapeau_repository.dart';
import '../community/widgets/chapeau_button.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _formatVisitDate(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

/// Shows exactly what the user recorded during a single visit. This is
/// historical information: [visit.starsAtVisit] is the restaurant's award at
/// the time of the visit and is shown as-is, never replaced by the
/// restaurant's current Michelin stars.
///
/// Also owns deleting this one visit — see [_confirmDelete]. Deleting pops
/// this screen with `true`, which RestaurantVisitsCard's onTap uses to
/// refresh Restaurant Detail's visit history immediately.
class VisitDetailScreen extends StatefulWidget {
  final Restaurant restaurant;

  /// Whether the restaurant name opens its detail page (2026-10-31, product
  /// owner: from Friends' Activity / a friend's verdict you continue to the
  /// venue). False when this screen was opened from that venue page
  /// itself, so a tap never stacks the same page again.
  final bool linkToVenue;
  final Visit visit;

  const VisitDetailScreen({
    super.key,
    required this.restaurant,
    this.linkToVenue = true,
    required this.visit,
  });

  @override
  State<VisitDetailScreen> createState() => _VisitDetailScreenState();
}

class _VisitDetailScreenState extends State<VisitDetailScreen> {
  late final _visitedRepo = VisitedRepository(Supabase.instance.client);
  late Visit _visit = widget.visit;
  bool _deleting = false;
  bool _updatingVisibility = false;

  // Friend Profile (editorial redesign) now opens this same screen for a
  // FRIEND's visit, not just the viewer's own — RLS already blocks the
  // actual mutation for a non-owner (visits_update/visits_delete are
  // owner-only), but the edit/delete controls themselves rendered
  // regardless of who was looking, which read as a broken app when they
  // failed rather than a restricted one. Gated on the view instead.
  bool get _isOwner =>
      Supabase.instance.client.auth.currentUser?.id == _visit.userId;

  // A visit someone shared with this member through an invite link
  // (20261101670000): its date follows theirs, so this says so and offers
  // no link of its own. Read on its own so the visit columns don't depend
  // on the migration.
  bool _sharedCopy = false;

  // Friends tagged on this visit (20261101850000). The server returns
  // only what this viewer may see: accepted companions for a friend,
  // every tag for the owner.
  List<VisitCompanion> _companions = const [];
  late final _companionRepo = VisitCompanionRepository(Supabase.instance.client);

  Future<void> _loadCompanions() async {
    try {
      final map = await _companionRepo.forVisits([_visit.id]);
      if (mounted) setState(() => _companions = map[_visit.id] ?? const []);
    } catch (_) {}
  }

  Future<void> _setCompanions(List<CompanionChoice> picked) async {
    try {
      final saved = await _companionRepo.setCompanions(_visit.id, [
        for (final c in picked) c.userId,
      ]);
      if (mounted) setState(() => _companions = saved);
    } catch (_) {
      if (mounted) _showSnack('Could not save who you were with.');
    }
  }

  @override
  void initState() {
    super.initState();
    _loadCompanions();
    if (_isOwner) {
      InviteLinkRepository(Supabase.instance.client)
          .isSharedCopy(_visit.id)
          .then((shared) {
            if (mounted && shared) setState(() => _sharedCopy = true);
          });
    }
  }

  void _inviteWithLink() => showShareInviteSheet(
    context,
    kind: InviteLinkKind.visit,
    visitId: _visit.id,
    subtitle:
        '${widget.restaurant.name}, ${_formatVisitDate(_visit.visitedOn)}',
  );

  void _showSnack(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: CsFonts.sans(color: AppColors.textPrimary),
        ),
        backgroundColor: isError ? AppColors.error : AppColors.forestGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // True once this visit was edited here, so leaving the screen hands
  // `true` back the way a delete does and the list behind it refreshes.
  bool _edited = false;

  Future<void> _openEdit() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) {
      _showSnack('Sign in required.');
      return;
    }
    final result = await showAddVisitFlow(
      context,
      userId: uid,
      initialVenue: RestaurantVenue(widget.restaurant),
      existingVisit: _visit,
    );
    if (result == null || !mounted) return;
    setState(() {
      _visit = result.visit;
      _edited = true;
    });
    _showSnack('Visit updated.', isError: false);
  }

  // A one-tap privacy switch in the menu, beside Edit (which can change
  // visibility too, with everything else) and Delete.
  Future<void> _toggleVisibility() async {
    if (_updatingVisibility) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) {
      _showSnack('Sign in required.');
      return;
    }
    final next = _visit.visibility == VisitVisibility.friends
        ? VisitVisibility.private
        : VisitVisibility.friends;
    setState(() => _updatingVisibility = true);
    try {
      final updated = await _visitedRepo.updateVisitVisibility(
        userId: uid,
        visitId: _visit.id,
        visibility: next,
      );
      if (!mounted) return;
      setState(() {
        _visit = updated;
        _updatingVisibility = false;
      });
      _showSnack(
        next == VisitVisibility.friends
            ? 'Friends can now see this visit.'
            : 'This visit is private again.',
        isError: false,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _updatingVisibility = false);
      _showSnack('Could not update. Please try again.');
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text(
          'Delete this visit?',
          style: CsFonts.serif(
            color: AppColors.textPrimary,
            fontSize: 18,
          ),
        ),
        content: Text(
          'This will permanently remove:\n'
          '• this visit\n'
          '• its ratings\n'
          '• notes\n'
          '• photos linked to this visit\n\n'
          'Other visits to this restaurant will NOT be affected.',
          style: CsFonts.sans(
            color: AppColors.textSecondary,
            fontSize: 14.5,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: CsFonts.sans(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Delete visit',
              style: CsFonts.sans(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || _deleting || !mounted) return;

    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) {
      _showSnack('Sign in required.');
      return;
    }

    setState(() => _deleting = true);
    try {
      await _visitedRepo.deleteVisitById(userId: uid, visitId: _visit.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      _showSnack('Could not delete visit. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = widget.restaurant;
    final visit = _visit;
    final stars = visit.starsAtVisit;
    final menuType = visit.menuType;
    final notes = visit.notes;

    return PopScope(
      canPop: !_edited,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(true);
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          backgroundColor: AppColors.ivory,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          foregroundColor: AppColors.forestGreen,
          actions: [
            if (!_isOwner)
              const SizedBox.shrink()
            else if (_deleting || _updatingVisibility)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: AppColors.forestGreen,
                    strokeWidth: 2,
                  ),
                ),
              )
            else
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                color: AppColors.card,
                onSelected: (value) {
                  if (value == 'edit') _openEdit();
                  if (value == 'visibility') _toggleVisibility();
                  if (value == 'delete') _confirmDelete();
                  if (value == 'share') {
                    showShareToGroupSheet(
                      context,
                      target: GroupShareTarget(
                        kind: GroupShareKind.visit,
                        id: visit.id,
                        label: restaurant.name,
                      ),
                    );
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.edit_outlined,
                          color: AppColors.textPrimary,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Edit visit',
                          style: CsFonts.sans(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'visibility',
                    child: Row(
                      children: [
                        Icon(
                          visit.visibility == VisitVisibility.friends
                              ? Icons.lock_open_rounded
                              : Icons.lock_outline_rounded,
                          color: AppColors.textPrimary,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          visit.visibility == VisitVisibility.friends
                              ? 'Make private'
                              : 'Make visible to friends',
                          style: CsFonts.sans(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'share',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.group_outlined,
                          color: AppColors.textPrimary,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Share to a group',
                          style: CsFonts.sans(color: AppColors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.error,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Delete visit',
                          style: CsFonts.sans(color: AppColors.error),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            0,
            CsSpacing.pageHorizontal,
            CsSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _VenueTitle(
                name: restaurant.name,
                onTap: widget.linkToVenue
                    ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              RestaurantDetailScreen(restaurant: restaurant),
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    _formatVisitDate(visit.visitedOn),
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                  if (stars != null && stars > 0) ...[
                    const SizedBox(width: 10),
                    StarRow(count: stars, size: 14),
                  ],
                  const SizedBox(width: 10),
                  Icon(
                    visit.visibility == VisitVisibility.friends
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                    color: AppColors.taupe,
                    size: 13,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    visit.visibility == VisitVisibility.friends
                        ? 'Visible to friends'
                        : 'Private',
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.taupe,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              // The Chapeaus friends gave this visit (product owner,
              // 2026-11-29: "can you see it somewhere on your visit that you
              // received a chapeau?").
              if (_isOwner)
                ReceivedChapeaus(
                  subject: ChapeauSubject.visit,
                  subjectId: visit.id,
                ),
              if (_sharedCopy) ...[
                const SizedBox(height: 6),
                Text(
                  'Shared with you. The date follows the original visit.',
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
              ],
              if (!_isOwner && _companions.any((c) => c.isAccepted)) ...[
                const SizedBox(height: 6),
                Text(
                  'With ${companionsLine([for (final c in _companions) if (c.isAccepted) c.label])}',
                  style: CsTypography.metadata.copyWith(color: AppColors.forestGreen),
                ),
              ],
              if (_isOwner && !_sharedCopy) ...[
                const SizedBox(height: 24),
                VisitCompanionsField(
                  companions: [
                    for (final c in _companions) CompanionChoice.fromCompanion(c),
                  ],
                  friendsVisible: _visit.visibility == VisitVisibility.friends,
                  onChanged: _setCompanions,
                ),
                const SizedBox(height: CsSpacing.sm),
                _InviteCard(onTap: _inviteWithLink),
              ],
              const SizedBox(height: 32),

              Text(
                'SCORES',
                style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
              ),
              const SizedBox(height: CsSpacing.md),
              // The same overall as the venue page's own "SCORES (Your
              // latest visit)" — never gold, which is for MICHELIN stars and
              // Keys only.
              VenueOverallScore(
                overall: visit.rating,
                scores: [
                  ScoreDimension(
                    label: 'Food',
                    value: visit.foodRating,
                  ),
                  ScoreDimension(
                    label: 'Service',
                    value: visit.serviceRating,
                  ),
                  ScoreDimension(
                    label: 'Wine',
                    value: visit.wineRating,
                  ),
                  ScoreDimension(
                    label: 'Atmosphere',
                    value: visit.atmosphereRating,
                  ),
                  ScoreDimension(
                    label: 'Value',
                    value: visit.valueRating,
                  ),
                ],
              ),

              if (menuType != null) ...[
                const SizedBox(height: 32),
                Text(
                  'MENU',
                  style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
                ),
                const SizedBox(height: 10),
                Text(
                  menuType.label,
                  style: CsTypography.bodyMedium.copyWith(
                    color: AppColors.forestGreen,
                  ),
                ),
              ],

              if (notes != null && notes.isNotEmpty) ...[
                const SizedBox(height: 32),
                Text(
                  'NOTES',
                  style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
                ),
                const SizedBox(height: 10),
                Text(
                  notes,
                  style: CsTypography.body.copyWith(
                    color: AppColors.forestGreen,
                  ),
                ),
              ],

              VisitWinesSection(visitId: visit.id, readOnly: !_isOwner),
              const SizedBox(height: 32),
              Text(
                'PHOTOS',
                style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
              ),
              const SizedBox(height: 10),
              VisitPhotosSection(
                visitId: visit.id,
                entityType: visit.entityType,
                entityId: visit.entityId,
                noun: 'visit',
                readOnly: !_isOwner,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// For someone not on Mantelier yet: shares this visit through an invite
/// link, so whoever accepts gets it in their own Passport and becomes a
/// friend. Friends already on Mantelier are tagged above it instead.
class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(CsSpacing.base),
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border.all(color: AppColors.cardBorder),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Not on Mantelier yet?',
                style: CsTypography.bodyMedium.copyWith(
                  color: AppColors.forestGreen,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Send a link. When they join, this visit goes into '
                'their Passport too, and you are friends straight away.',
                style: CsTypography.metadata,
              ),
            ],
          ),
        ),
        const SizedBox(width: CsSpacing.md),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            backgroundColor: AppColors.deepGreen,
            foregroundColor: AppColors.textOnDark,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: CsSpacing.base),
            minimumSize: const Size(44, 44),
          ),
          child: const Text('Invite'),
        ),
      ],
    ),
  );
}

/// The restaurant name as the screen title. With [onTap], it opens the restaurant's
/// own page: a quiet chevron beside the name, no button chrome.
class _VenueTitle extends StatelessWidget {
  final String name;
  final VoidCallback? onTap;
  const _VenueTitle({required this.name, this.onTap});

  @override
  Widget build(BuildContext context) {
    final title = Text(
      name,
      style: CsTypography.screenTitle.copyWith(color: AppColors.forestGreen),
    );
    if (onTap == null) return title;
    return Semantics(
      button: true,
      label: 'Open $name',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.small),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(child: title),
            const SizedBox(width: CsSpacing.xs),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.taupe,
              size: 26,
            ),
          ],
        ),
      ),
    );
  }
}
