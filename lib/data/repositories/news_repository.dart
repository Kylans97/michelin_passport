import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/hotel.dart';
import '../../models/news_article.dart';
import '../../models/private_chef.dart';
import '../../models/restaurant.dart';
import 'hotel_repository.dart' show hotelFullColumns;
import '../../models/private_chef_photo.dart';
import 'private_chef_repository.dart'
    show PrivateChefRepository, privateChefFullColumns;
import 'restaurant_repository.dart' show restaurantFullColumns;

/// News V1. Publishing happens by hand, via the Supabase dashboard as
/// service_role — there is no admin screen and no write method here on
/// purpose. `news_articles_public_read`'s own RLS policy is the only
/// filter that matters (status = 'published' and published_at in the
/// past); this repository trusts it rather than duplicating the
/// condition client-side.
class NewsRepository {
  NewsRepository(this._client);

  final SupabaseClient _client;

  Future<List<NewsArticle>> getPublishedArticles() async {
    final rows = await _client
        .from('news_articles')
        .select(_articleColumns)
        .order('published_at', ascending: false);
    return (rows as List)
        .map((r) => NewsArticle.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  static const _articleColumns =
      'id, section, title, card_title, body, image_url, link_url, '
      'published_at, focus_x, focus_y';

  /// The published articles that mention [chefId] (news_article_chefs),
  /// newest first — the reverse of [loadLinkedVenues], for the chef's own
  /// page. RLS on news_articles leaves out anything unpublished.
  Future<List<NewsArticle>> loadArticlesForChef(String chefId) async {
    final links = await _client
        .from('news_article_chefs')
        .select('news_article_id')
        .eq('chef_id', chefId);
    final ids = [
      for (final row in links as List) row['news_article_id'] as String,
    ];
    if (ids.isEmpty) return const [];
    final rows = await _client
        .from('news_articles')
        .select(_articleColumns)
        .inFilter('id', ids)
        .order('published_at', ascending: false);
    return (rows as List)
        .map((r) => NewsArticle.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  /// The photos inside [articleId] (news_article_photos,
  /// 20261101270000), in reading order. The header photo is the
  /// article's own image_url, not one of these.
  Future<List<NewsArticlePhoto>> loadPhotos(String articleId) async {
    final rows = await _client
        .from('news_article_photos')
        .select(
          'id, image_url, caption, after_paragraph, display_order, '
          'focus_x, focus_y, size',
        )
        .eq('news_article_id', articleId)
        .order('after_paragraph')
        .order('display_order');
    return [
      for (final row in rows as List)
        NewsArticlePhoto.fromJson(row as Map<String, dynamic>),
    ];
  }

  /// The restaurants/hotels/chefs linked to [articleId] — mirrors
  /// EventsRepository.loadLinkedVenues exactly: one join-table id lookup
  /// per type, then one batched `_full` lookup per type, never one query
  /// per linked venue. `news_article_restaurants`/`_hotels`/`_chefs` carry
  /// no `is_host`/`is_venue` flags the way `event_*` do — every link here
  /// just means "this article mentions this venue," so there's nothing to
  /// filter on beyond the link's existence.
  Future<NewsArticleVenues> loadLinkedVenues(String articleId) async {
    final restaurantLinksFuture = _client
        .from('news_article_restaurants')
        .select('restaurant_id')
        .eq('news_article_id', articleId);
    final hotelLinksFuture = _client
        .from('news_article_hotels')
        .select('hotel_id')
        .eq('news_article_id', articleId);
    final chefLinksFuture = _client
        .from('news_article_chefs')
        .select('chef_id')
        .eq('news_article_id', articleId);

    final restaurantLinks = await restaurantLinksFuture;
    final hotelLinks = await hotelLinksFuture;
    final chefLinks = await chefLinksFuture;

    final restaurantIds = [
      for (final row in restaurantLinks as List) row['restaurant_id'] as String,
    ];
    final hotelIds = [
      for (final row in hotelLinks as List) row['hotel_id'] as String,
    ];
    final chefIds = [
      for (final row in chefLinks as List) row['chef_id'] as String,
    ];

    final restaurantsFuture = restaurantIds.isEmpty
        ? Future.value(const <Restaurant>[])
        : _client
              .from('restaurants_full')
              .select(restaurantFullColumns)
              .inFilter('id', restaurantIds)
              .then(
                (rows) => [
                  for (final row in rows as List)
                    Restaurant.fromJson(row as Map<String, dynamic>),
                ],
              );
    final hotelsFuture = hotelIds.isEmpty
        ? Future.value(const <Hotel>[])
        : _client
              .from('hotels_full')
              .select(hotelFullColumns)
              .inFilter('id', hotelIds)
              .then(
                (rows) => [
                  for (final row in rows as List)
                    Hotel.fromJson(row as Map<String, dynamic>),
                ],
              );
    final chefsFuture = chefIds.isEmpty
        ? Future.value(const <PrivateChef>[])
        : _client
              .from('private_chefs_full')
              .select(privateChefFullColumns)
              .inFilter('id', chefIds)
              .then(
                (rows) => [
                  for (final row in rows as List)
                    PrivateChef.fromJson(row as Map<String, dynamic>),
                ],
              );

    // A chef's face lives in private_chef_photos, not profile_image_url
    // (empty for every chef onboarded through the photo flow), so the row
    // took the line drawing (2026-12-02, Lucas de Jager). Same lookup the
    // Private Chefs list uses; a failure just leaves the drawing.
    final chefPhotosFuture = chefIds.isEmpty
        ? Future.value(const <String, PrivateChefPhoto>{})
        : PrivateChefRepository(_client)
              .getCoverPhotos(chefIds)
              .catchError((Object _) => const <String, PrivateChefPhoto>{});

    return NewsArticleVenues(
      restaurants: await restaurantsFuture,
      hotels: await hotelsFuture,
      chefs: await chefsFuture,
      chefPhotos: await chefPhotosFuture,
    );
  }
}

/// Return type for [NewsRepository.loadLinkedVenues] — the twin of
/// EventsRepository's own `EventVenues`, extended with chefs (News V1
/// links to any venue type; events' own linking predates chef support
/// being added the same way).
class NewsArticleVenues {
  final List<Restaurant> restaurants;
  final List<Hotel> hotels;
  final List<PrivateChef> chefs;

  /// Each chef's card photo (else cover) by chef id; a chef without one is
  /// absent.
  final Map<String, PrivateChefPhoto> chefPhotos;

  const NewsArticleVenues({
    required this.restaurants,
    required this.hotels,
    required this.chefs,
    this.chefPhotos = const {},
  });

  bool get isEmpty => restaurants.isEmpty && hotels.isEmpty && chefs.isEmpty;
}
