import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/editor_note_section.dart';
import '../../data/repositories/editor_note_repository.dart';
import '../../data/repositories/hottest_places_repository.dart';
import '../../data/repositories/review_repository.dart';

/// Where a writer (can_write_editor_notes(): admins today) writes, edits,
/// publishes or removes the editor's note on one venue (20261102150000).
/// Reached from the venue page's own link and from Review. Every write is
/// an RPC that checks the permission again server-side.
///
/// For a restaurant it also holds the "Hottest place" mark
/// (set_hottest_place(), admins only): marking one without a published
/// note puts it on Review's list of notes to write. The switch shows for
/// admins only (product owner, 2026-12-01): an editor (20261102260000)
/// writes notes but may not mark hottest places, and saving a note never
/// marks one.
///
/// Pops with true after a save or removal; callers refresh whenever it
/// closes, since the hottest mark changes without a pop.
class EditorNoteEditorScreen extends StatefulWidget {
  final String venueType;
  final String venueId;
  final String venueName;
  final EditorNoteRepository? repository;
  final HottestPlacesRepository? hottestRepository;

  /// Whether the signed-in member is an admin (is_admin()); tests pass
  /// their own. Only admins see the Hottest place switch.
  final Future<bool> Function()? isAdmin;

  const EditorNoteEditorScreen({
    super.key,
    required this.venueType,
    required this.venueId,
    required this.venueName,
    this.repository,
    this.hottestRepository,
    this.isAdmin,
  });

  static const maxLength = 1200;

  @override
  State<EditorNoteEditorScreen> createState() => _EditorNoteEditorScreenState();
}

class _EditorNoteEditorScreenState extends State<EditorNoteEditorScreen> {
  late final EditorNoteRepository _repo =
      widget.repository ?? EditorNoteRepository(Supabase.instance.client);
  late final HottestPlacesRepository _hottestRepo =
      widget.hottestRepository ??
      HottestPlacesRepository(Supabase.instance.client);
  final _controller = TextEditingController();
  EditorNoteDraft? _existing;

  // Restaurants only; null until known (or on a failed lookup, when the
  // switch stays hidden rather than guessing).
  bool? _hottest;
  bool _hottestBusy = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.venueType == 'restaurant') _loadHottest();
  }

  Future<void> _loadHottest() async {
    try {
      final isAdmin =
          widget.isAdmin ?? ReviewRepository(Supabase.instance.client).isAdmin;
      if (!await isAdmin()) return; // editors: no switch
      final hottest = await _hottestRepo.isHottest(widget.venueId);
      if (mounted) setState(() => _hottest = hottest);
    } catch (_) {
      // Leave the switch hidden.
    }
  }

  Future<void> _setHottest(bool value) async {
    setState(() {
      _hottestBusy = true;
      _error = null;
    });
    try {
      await _hottestRepo.setHottest(widget.venueId, hottest: value);
      if (!mounted) return;
      setState(() {
        _hottest = value;
        _hottestBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hottestBusy = false;
        _error = 'Could not change the hottest place mark. Please try again.';
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final draft = await _repo.loadDraft(
        venueType: widget.venueType,
        venueId: widget.venueId,
      );
      if (!mounted) return;
      setState(() {
        _existing = draft;
        _controller.text = draft?.body ?? '';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load the note. Go back and try again.';
      });
    }
  }

  Future<void> _save({required bool publish}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _repo.save(
        venueType: widget.venueType,
        venueId: widget.venueId,
        body: _controller.text.trim(),
        publish: publish,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not save the note. Please try again.';
      });
    }
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.warmWhite,
        title: Text(
          'Remove this note?',
          style: CsTypography.placeTitle.copyWith(
            color: AppColors.forestGreen,
            fontSize: 18,
          ),
        ),
        content: Text(
          'It disappears from the page straight away and cannot be brought back.',
          style: CsTypography.metadata.copyWith(color: AppColors.taupe),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: CsTypography.bodyMedium.copyWith(color: AppColors.taupe),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Remove',
              style: CsTypography.bodyMedium.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _repo.delete(venueType: widget.venueType, venueId: widget.venueId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not remove the note. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text.trim();
    final canSave = !_busy && text.isNotEmpty;
    final status = switch (_existing) {
      null => 'No note yet.',
      final d when d.isPublished =>
        'Published. Changes go live when you publish.',
      _ => 'Draft. Only writers can see it.',
    };

    return Scaffold(
      backgroundColor: AppColors.warmWhite,
      appBar: AppBar(
        title: Text(
          'Editor\'s note',
          style: CsTypography.placeTitle.copyWith(
            color: AppColors.forestGreen,
            fontSize: 18,
          ),
        ),
        backgroundColor: AppColors.warmWhite,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: AppColors.forestGreen),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.forestGreen,
                strokeWidth: 1.5,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.base,
                CsSpacing.pageHorizontal,
                CsSpacing.section,
              ),
              children: [
                Text(
                  widget.venueName,
                  style: CsTypography.placeTitle.copyWith(
                    color: AppColors.forestGreen,
                  ),
                ),
                const SizedBox(height: CsSpacing.xs),
                Text(
                  status,
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
                if (_hottest != null) ...[
                  const SizedBox(height: CsSpacing.base),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _hottest!,
                    onChanged: _hottestBusy || _busy ? null : _setHottest,
                    activeTrackColor: AppColors.forestGreen,
                    title: Text(
                      'Hottest place',
                      style: CsTypography.bodyMedium.copyWith(
                        color: AppColors.forestGreen,
                      ),
                    ),
                    subtitle: Text(
                      'Shown in Community. Needs a published note.',
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: CsSpacing.lg),
                TextField(
                  controller: _controller,
                  enabled: !_busy,
                  minLines: 6,
                  maxLines: 14,
                  maxLength: EditorNoteEditorScreen.maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  style: CsTypography.reading.copyWith(
                    color: AppColors.forestGreen,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Why this place, in our own words.',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (text.isNotEmpty) ...[
                  const SizedBox(height: CsSpacing.lg),
                  Text(
                    'ON THE PAGE',
                    style: CsTypography.eyebrow.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                  const SizedBox(height: CsSpacing.md),
                  EditorNoteSection(text: text),
                ],
                if (_error != null) ...[
                  const SizedBox(height: CsSpacing.md),
                  Text(
                    _error!,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: CsSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: CsPrimaryButton(
                    label: 'Publish',
                    surface: CsSurface.light,
                    loading: _busy,
                    onTap: canSave ? () => _save(publish: true) : null,
                  ),
                ),
                const SizedBox(height: CsSpacing.sm),
                Center(
                  child: TextButton(
                    onPressed: canSave ? () => _save(publish: false) : null,
                    child: Text(
                      (_existing?.isPublished ?? false)
                          ? 'Take offline, keep as draft'
                          : 'Save as draft',
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.forestGreen,
                      ),
                    ),
                  ),
                ),
                if (_existing != null)
                  Center(
                    child: TextButton(
                      onPressed: _busy ? null : _delete,
                      child: Text(
                        'Remove note',
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
