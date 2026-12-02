import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../models/news_article.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/widgets/detail_section_heading.dart';
import '../../../core/widgets/light_list_row.dart';
import '../news_screen.dart' show newsMetaLine;

/// "IN THE NEWS" on a private chef's page: the published articles that
/// link to the chef (news_article_chefs), the reverse of an article's own
/// "IN THIS INTERVIEW". Same calm, text-led row as [HostedEventsSection]
/// on the same page, and like it renders nothing when [articles] is empty.
class NewsMentionsSection extends StatelessWidget {
  final List<NewsArticle> articles;
  final ValueChanged<NewsArticle> onTapArticle;

  const NewsMentionsSection({
    super.key,
    required this.articles,
    required this.onTapArticle,
  });

  @override
  Widget build(BuildContext context) {
    if (articles.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DetailSectionHeading('In the news'),
        const SizedBox(height: CsSpacing.sm),
        // Rows with the article's photo (2026-12-02; bordered cards before).
        for (final a in articles)
          LightListRow(
            thumbnail: (a.imageUrl ?? '').isEmpty
                ? null
                : ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: AppNetworkImage(
                        a.imageUrl!,
                        fit: BoxFit.cover,
                        alignment: Alignment(a.alignmentX, a.alignmentY),
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: AppColors.forestGreen),
                      ),
                    ),
                  ),
            title: a.shortTitle,
            detail: newsMetaLine(a),
            onTap: () => onTapArticle(a),
          ),
      ],
    );
  }
}
