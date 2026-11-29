import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/app_network_image.dart';

/// Photo, or an initial in Spectral — this screen's own small identity
/// component (distinct from [FriendsStack]'s multi-avatar stack).
/// [fallbackBackground]/[fallbackTextColor] are exposed rather than fixed
/// because the header needs two different fallback treatments side by
/// side (the friend "op ivoor met ink-green", the viewer "op donker
/// goud") — a single hardcoded pair would only ever fit one of the two.
class FriendProfileAvatar extends StatelessWidget {
  final String? photoUrl;
  final String label;
  final double size;
  final Color ringColor;
  final Color fallbackBackground;
  final Color fallbackTextColor;
  final bool italic;

  const FriendProfileAvatar({
    super.key,
    required this.photoUrl,
    required this.label,
    this.size = 84,
    this.ringColor = AppColors.secondaryOnDark,
    this.fallbackBackground = AppColors.green800,
    this.fallbackTextColor = AppColors.textOnDark,
    this.italic = true,
  });

  String get _initial {
    final trimmed = label.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fallbackBackground,
        border: Border.all(color: ringColor, width: 1),
      ),
      child: (photo != null && photo.isNotEmpty)
          ? AppNetworkImage(
              photo,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _InitialGlyph(
                text: _initial,
                size: size,
                color: fallbackTextColor,
                italic: italic,
              ),
            )
          : _InitialGlyph(
              text: _initial,
              size: size,
              color: fallbackTextColor,
              italic: italic,
            ),
    );
  }
}

class _InitialGlyph extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final bool italic;
  const _InitialGlyph({
    required this.text,
    required this.size,
    required this.color,
    required this.italic,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      text,
      style: CsTypography.editorialTitle(
        size: size * 0.36,
        italic: italic,
      ).copyWith(color: color),
    ),
  );
}

/// A photo, or a dark-green fallback tile with a 1px hairline border (gold
/// until 2026-11-22, kept now for stars and Keys only) and the
/// venue's own initial in Spectral italic ivory (never gold — that would
/// be gold TEXT, which this redesign forbids; the border is ornament, the
/// initial is text) — this screen's own photo fallback, never the old "M"
/// placeholder.
class PhotoOrTile extends StatelessWidget {
  final String? photoUrl;
  final String venueName;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  const PhotoOrTile({
    super.key,
    required this.photoUrl,
    required this.venueName,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(2)),
  });

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl;
    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.green800,
          border: Border.all(color: AppColors.hairlineOnGreen, width: 1),
        ),
        child: (photo != null && photo.isNotEmpty)
            ? AppNetworkImage(
                photo,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _TileInitial(venueName: venueName),
              )
            : _TileInitial(venueName: venueName),
      ),
    );
  }
}

class _TileInitial extends StatelessWidget {
  final String venueName;
  const _TileInitial({required this.venueName});

  @override
  Widget build(BuildContext context) {
    final trimmed = venueName.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    return Center(
      child: Text(
        initial,
        style: CsTypography.editorialTitle(
          size: 22,
          italic: true,
        ).copyWith(color: AppColors.textOnDark),
      ),
    );
  }
}

/// A small round photo-or-initial thumbnail — Overview's "N in common"
/// bar uses two of these, overlapped. Distinct from [FriendProfileAvatar]
/// (round but venue-flavoured, not person-flavoured) and from
/// [PhotoOrTile] (round, not the squared-off venue-row tile).
class RoundVenueThumbnail extends StatelessWidget {
  final String? photoUrl;
  final String venueName;
  final double size;

  const RoundVenueThumbnail({
    super.key,
    required this.photoUrl,
    required this.venueName,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl;
    final trimmed = venueName.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.green800,
        border: Border.all(color: AppColors.hairlineOnGreen, width: 1),
      ),
      child: (photo != null && photo.isNotEmpty)
          ? AppNetworkImage(
              photo,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Center(
                child: Text(
                  initial,
                  style: CsTypography.editorialTitle(
                    size: size * 0.38,
                    italic: true,
                  ).copyWith(color: AppColors.textOnDark),
                ),
              ),
            )
          : Center(
              child: Text(
                initial,
                style: CsTypography.editorialTitle(
                  size: size * 0.38,
                  italic: true,
                ).copyWith(color: AppColors.textOnDark),
              ),
            ),
    );
  }
}
