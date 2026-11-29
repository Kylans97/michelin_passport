import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/subtle_text_action.dart';
import '../../data/repositories/venue_signature_dish_repository.dart';
import '../../models/managed_venue.dart';
import '../../models/venue_about_submission.dart';
import '../../models/venue_signature_dish.dart';

/// Signature dish, reached from a venue's landing page
/// (VenueManagementScreen): the chef's favourite dish, its story and,
/// if they like, a version to make at home (testers, 2026-11-29). Text
/// only. Restaurants and hotels.
///
/// Same path as the team: it is reviewed by hand before it shows, and
/// the outcome appears here. Taking the dish off the page needs no review.
class VenueSignatureDishScreen extends StatefulWidget {
  final ManagedVenue venue;
  final VenueSignatureDishRepository? repository;

  const VenueSignatureDishScreen({
    super.key,
    required this.venue,
    this.repository,
  });

  /// The landing page's one-line summary.
  static String summary(SignatureDish? current, SignatureDishSubmission? mine) {
    final waiting = mine?.status == VenueAboutSubmissionStatus.pending;
    return [
      current == null ? 'No dish shown yet' : current.dishName,
      if (waiting) 'Awaiting review',
    ].join(' · ');
  }

  @override
  State<VenueSignatureDishScreen> createState() =>
      _VenueSignatureDishScreenState();
}

class _DishState {
  final SignatureDish? current;
  final SignatureDishSubmission? mine;
  const _DishState(this.current, this.mine);
}

class _VenueSignatureDishScreenState extends State<VenueSignatureDishScreen> {
  late final _repo =
      widget.repository ??
      VenueSignatureDishRepository(Supabase.instance.client);
  late Future<_DishState> _future;
  final _name = TextEditingController();
  final _story = TextEditingController();
  final _home = TextEditingController();
  bool _prefilled = false;
  bool _busy = false;
  String? _error;

  String get _type => widget.venue.venueTypeWireValue;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _story.dispose();
    _home.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _future = () async {
        final (current, mine) = await (
          _repo.loadCurrent(venueType: _type, venueId: widget.venue.id),
          _repo.loadMyLatest(venueType: _type, venueId: widget.venue.id),
        ).wait;
        if (!_prefilled) {
          // Prefill with what the manager last wrote (pending or
          // rejected), else what is live, so a change is an edit.
          final dish = mine?.dish ?? current;
          if (dish != null) {
            _name.text = dish.dishName;
            _story.text = dish.story;
            _home.text = dish.homeVersion ?? '';
          }
          _prefilled = true;
        }
        return _DishState(current, mine);
      }();
    });
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final story = _story.text.trim();
    if (name.isEmpty || story.isEmpty) {
      setState(() => _error = 'Give the dish a name and its story.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _repo.submit(
        venueType: _type,
        venueId: widget.venue.id,
        dish: SignatureDish(
          dishName: name,
          story: story,
          homeVersion: _home.text.trim().isEmpty ? null : _home.text.trim(),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Submitted for review.')));
      _load();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not submit. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _busy = true);
    try {
      await _repo.remove(venueType: _type, venueId: widget.venue.id);
      if (!mounted) return;
      _name.clear();
      _story.clear();
      _home.clear();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Taken off your page.')));
      _load();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not take it off. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller,
    int maxLength, {
    int maxLines = 1,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(top: CsSpacing.md),
    child: TextField(
      controller: controller,
      maxLength: maxLength,
      maxLines: maxLines,
      minLines: maxLines > 1 ? 3 : 1,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        alignLabelWithHint: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.warmWhite,
    appBar: AppBar(
      title: Text(
        'Signature dish',
        style: CsTypography.placeTitle.copyWith(
          color: AppColors.forestGreen,
          fontSize: 18,
        ),
      ),
      backgroundColor: AppColors.warmWhite,
      surfaceTintColor: Colors.transparent,
      iconTheme: const IconThemeData(color: AppColors.forestGreen),
    ),
    body: FutureBuilder<_DishState>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: AppColors.forestGreen,
              strokeWidth: 1.5,
            ),
          );
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(CsSpacing.xl),
              child: Text(
                'Something went wrong. Pull down to try again.',
                textAlign: TextAlign.center,
                style: CsTypography.body.copyWith(color: AppColors.taupe),
              ),
            ),
          );
        }
        final state = snap.data!;
        final mine = state.mine;
        final showStatus =
            mine != null && mine.status != VenueAboutSubmissionStatus.approved;
        return ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: CsSpacing.pageHorizontal,
            vertical: CsSpacing.md,
          ),
          children: [
            Text(
              "The dish your chef is proudest of, and the story behind it. "
              "Add a version guests can make at home if you like. It is "
              "reviewed by hand before it appears on your page, and you'll "
              "see the outcome here. Please write in English.",
              style: CsTypography.body.copyWith(
                color: AppColors.forestGreen,
                height: 1.5,
              ),
            ),
            if (showStatus) ...[
              const SizedBox(height: CsSpacing.lg),
              _Status(submission: mine),
            ],
            const SizedBox(height: CsSpacing.sm),
            _field('Dish', _name, signatureDishNameMaxLength),
            _field(
              'Its story',
              _story,
              signatureDishStoryMaxLength,
              maxLines: 5,
            ),
            _field(
              'Make it at home (optional)',
              _home,
              signatureDishHomeVersionMaxLength,
              maxLines: 10,
              hint: 'Ingredients and steps, in plain words.',
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: CsSpacing.xs),
                child: Text(
                  _error!,
                  style: CsTypography.metadata.copyWith(color: AppColors.error),
                ),
              ),
            const SizedBox(height: CsSpacing.md),
            CsPrimaryButton(
              label: 'Submit for review',
              surface: CsSurface.light,
              onTap: _busy ? null : _submit,
            ),
            if (state.current != null ||
                mine?.status == VenueAboutSubmissionStatus.pending) ...[
              const SizedBox(height: CsSpacing.md),
              SubtleTextAction(
                label: 'Take it off my page',
                onTap: _busy ? () {} : _remove,
              ),
            ],
            const SizedBox(height: CsSpacing.xl),
          ],
        );
      },
    ),
  );
}

class _Status extends StatelessWidget {
  final SignatureDishSubmission submission;
  const _Status({required this.submission});

  @override
  Widget build(BuildContext context) {
    final pending = submission.status == VenueAboutSubmissionStatus.pending;
    final note = submission.reviewNote?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              pending
                  ? Icons.hourglass_top_outlined
                  : Icons.storefront_outlined,
              color: AppColors.forestGreen,
              size: 18,
            ),
            const SizedBox(width: CsSpacing.sm),
            Expanded(
              child: Text(
                pending
                    ? 'Your latest submission is awaiting review.'
                    : "Your latest submission wasn't approved. It's below, "
                          'ready to revise.',
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
            ),
          ],
        ),
        if (!pending && note.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            note,
            style: CsTypography.metadata.copyWith(color: AppColors.taupe),
          ),
        ],
      ],
    );
  }
}
