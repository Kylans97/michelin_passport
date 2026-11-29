import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_typography.dart';
import '../../data/repositories/member_list_repository.dart';
import '../../models/member_list.dart';

/// Sends a list's link with the iOS share sheet: to friends in a chat,
/// or to someone without the app (`mantelier.app/l/<token>` opens the app
/// when it is installed, the website's page when it isn't).
///
/// A list that is not yet "Anyone with the link" asks first, and is set
/// to it on Yes: a link to a list nobody may open would be a dead end.
/// Returns the list as it now is, or null when nothing was shared.
Future<MemberListDetail?> shareMemberList(
  BuildContext context, {
  required MemberListDetail list,
  required MemberListRepository repository,
  Future<void> Function(ShareParams params)? share,
}) async {
  var current = list;
  final token = current.shareToken;
  if (!current.isOwner || token == null) return null;
  if (current.visibility != MemberListVisibility.link) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.warmWhite,
        title: Text('Share with a link?', style: CsTypography.sectionTitle),
        content: Text(
          'Anyone you send the link to can open this list, also without the '
          'app. They see your first name only, and your friends see the list '
          'too. You can make it private again at any time.',
          style: CsTypography.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Share'),
          ),
        ],
      ),
    );
    if (ok != true) return null;
    await repository.setVisibility(current.id, MemberListVisibility.link);
    current = current.copyWith(visibility: MemberListVisibility.link);
  }
  if (!context.mounted) return current;
  final box = context.findRenderObject() as RenderBox?;
  final params = ShareParams(
    text: current.shareMessage(memberListUrl(token)),
    subject: current.title,
    sharePositionOrigin: box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size,
  );
  if (share != null) {
    await share(params);
  } else {
    await SharePlus.instance.share(params);
  }
  trackFeatureUsed(AnalyticsEvent.memberListShared);
  return current;
}
