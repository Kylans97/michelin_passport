/// One kind of place in the Mantelier Selection (`selection_categories`,
/// 20261102470000): Gastronomic, Chef's counter, Bistro, Wine bar, Small
/// plates. Our editorial call, like the Selection itself; a restaurant has
/// one or two, main one first.
class SelectionCategory {
  final String slug;
  final String name;

  /// The short text above a chapter in the guide; null until written.
  final String? intro;
  final int displayOrder;

  const SelectionCategory({
    required this.slug,
    required this.name,
    this.intro,
    required this.displayOrder,
  });

  factory SelectionCategory.fromJson(Map<String, dynamic> json) =>
      SelectionCategory(
        slug: json['slug'] as String,
        name: json['name'] as String,
        intro: switch ((json['intro'] as String?)?.trim()) {
          final t? when t.isNotEmpty => t,
          _ => null,
        },
        displayOrder: (json['display_order'] as num).toInt(),
      );
}
