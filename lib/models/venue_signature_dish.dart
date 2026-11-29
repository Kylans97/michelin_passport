import 'venue_about_submission.dart' show VenueAboutSubmissionStatus;

/// Longest dish name, story and home version, matching the database
/// checks (20261101990000).
const signatureDishNameMaxLength = 80;
const signatureDishStoryMaxLength = 400;
const signatureDishHomeVersionMaxLength = 1500;

/// A venue's signature dish (testers, 2026-11-29: "Favoriet gerecht van
/// een bepaalde chef… met misschien ook een maak het thuis editie"). The
/// venue's own words, reviewed before they show (CLAUDE.md,
/// venue-supplied content). Text only.
class SignatureDish {
  final String dishName;
  final String story;

  /// The "make it at home" version, plain text, or null.
  final String? homeVersion;

  const SignatureDish({
    required this.dishName,
    required this.story,
    this.homeVersion,
  });

  factory SignatureDish.fromJson(Map<String, dynamic> json) {
    final home = (json['home_version'] as String?)?.trim();
    return SignatureDish(
      dishName: json['dish_name'] as String,
      story: json['story'] as String,
      homeVersion: home == null || home.isEmpty ? null : home,
    );
  }
}

/// The manager's own latest submission, with its review state.
class SignatureDishSubmission {
  final String id;
  final SignatureDish dish;
  final VenueAboutSubmissionStatus status;
  final DateTime submittedAt;
  final String? reviewNote;

  const SignatureDishSubmission({
    required this.id,
    required this.dish,
    required this.status,
    required this.submittedAt,
    this.reviewNote,
  });

  factory SignatureDishSubmission.fromJson(Map<String, dynamic> json) =>
      SignatureDishSubmission(
        id: json['id'] as String,
        dish: SignatureDish.fromJson(json),
        status: VenueAboutSubmissionStatus.fromWire(json['status'] as String),
        submittedAt: DateTime.parse(json['submitted_at'] as String),
        reviewNote: json['review_note'] as String?,
      );
}
