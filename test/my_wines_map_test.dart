// The My wines globe (product owner, 2026-11-29): a member's wines placed
// by region and village, only through the linked estate, and the sheet a
// tap on a filled region opens.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/data/repositories/visit_wine_repository.dart';
import 'package:michelin_passport/features/map/globe/globe_camera.dart';
import 'package:michelin_passport/features/map/globe/globe_region_layer.dart';
import 'package:michelin_passport/features/map/wine/my_wines_region_sheet.dart';
import 'package:michelin_passport/models/my_wines_map.dart';
import 'package:michelin_passport/models/visit_wine.dart';
import 'package:michelin_passport/models/wine_atlas.dart';

CellarWine _wine(String name, {String? estate, DateTime? date, int? year}) =>
    CellarWine(
      wine: VisitWine(
        producer: name,
        wineName: name,
        vintage: year,
        vineyardId: estate,
      ),
      date: date,
    );

const _bordeaux = 'region-bdx';
const _burgundy = 'region-bgy';

final _places = {
  'pichon': const EstatePlace(
    vineyardId: 'pichon',
    regionId: _bordeaux,
    villageCode: 'FR_33314',
    villageName: 'Pauillac',
  ),
  'palmer': const EstatePlace(
    vineyardId: 'palmer',
    regionId: _bordeaux,
    villageCode: 'FR_33268',
    villageName: 'Margaux-Cantenac',
  ),
  'nowhere-village': const EstatePlace(
    vineyardId: 'nowhere-village',
    regionId: _bordeaux,
  ),
  'leflaive': const EstatePlace(
    vineyardId: 'leflaive',
    regionId: _burgundy,
    villageCode: 'FR_21512',
    villageName: 'Puligny-Montrachet',
  ),
};

const _region = WineRegion(
  id: _bordeaux,
  code: 'wr_bdx',
  name: 'Bordeaux',
  countryCode: 'FR',
  countryName: 'France',
  latitude: 44.8,
  longitude: -0.6,
  summary: 'Left and right bank.',
);

void main() {
  group('EstatePlace.fromRow', () {
    test('an estate without a region places nothing', () {
      expect(EstatePlace.fromRow({'id': 'v', 'wine_region_id': null}), isNull);
    });

    test('village name only with a village code', () {
      final place = EstatePlace.fromRow({
        'id': 'v',
        'wine_region_id': 'r',
        'commune_code': null,
        'commune_name': 'Stray',
      })!;
      expect(place.villageCode, isNull);
      expect(place.villageName, isNull);
    });
  });

  group('MyWinesMap.build', () {
    test('groups by region and village, never by producer name', () {
      final map = MyWinesMap.build([
        _wine('Pichon 2016', estate: 'pichon'),
        _wine('Pichon 2010', estate: 'pichon'),
        _wine('Palmer', estate: 'palmer'),
        _wine('Leflaive', estate: 'leflaive'),
        // Same name as a placed wine, but no estate: not placed.
        _wine('Pichon 2016'),
        // Linked to an estate without a region yet.
        _wine('Somewhere', estate: 'unknown-estate'),
      ], _places);

      expect(map.countIn(_bordeaux), 3);
      expect(map.countIn(_burgundy), 1);
      expect(map.placed, 4);
      expect(map.unplaced, 2);
      expect(map.regions[_bordeaux]!.map((v) => v.name), [
        'Margaux-Cantenac',
        'Pauillac',
      ]);
    });

    test('keeps the cellar order inside a village', () {
      final map = MyWinesMap.build([
        _wine('newer', estate: 'pichon'),
        _wine('older', estate: 'pichon'),
      ], _places);
      expect(map.regions[_bordeaux]!.single.wines.map((w) => w.wine.title), [
        'newer',
        'older',
      ]);
    });

    test('the region-wide group comes after the named villages', () {
      final map = MyWinesMap.build([
        _wine('a', estate: 'nowhere-village'),
        _wine('b', estate: 'pichon'),
      ], _places);
      final villages = map.regions[_bordeaux]!;
      expect(villages.first.name, 'Pauillac');
      expect(villages.last.code, isNull);
    });

    test('empty cellar is empty', () {
      final map = MyWinesMap.build(const [], _places);
      expect(map.isEmpty, isTrue);
      expect(map.placed, 0);
    });
  });

  group('village centres', () {
    test('a village gets its centre; the region-wide group none', () {
      final map = MyWinesMap.build(
        [
          _wine('a', estate: 'pichon'),
          _wine('b', estate: 'nowhere-village'),
          _wine('c', estate: 'palmer'),
        ],
        _places,
        centres: {villageKey(_bordeaux, 'FR_33314'): (45.19788, -0.76693)},
      );
      final byCode = {for (final v in map.regions[_bordeaux]!) v.code: v};
      expect(byCode['FR_33314']!.hasCentre, isTrue);
      expect(byCode['FR_33314']!.latitude, 45.19788);
      // Margaux has no centre loaded: no dot, still listed.
      expect(byCode['FR_33268']!.hasCentre, isFalse);
      expect(byCode[null]!.hasCentre, isFalse);
    });

    test('a centre keyed to another region is not used', () {
      final map = MyWinesMap.build(
        [_wine('a', estate: 'pichon')],
        _places,
        centres: {villageKey(_burgundy, 'FR_33314'): (1, 1)},
      );
      expect(map.regions[_bordeaux]!.single.hasCentre, isFalse);
    });

    Widget layer(double zoom) => MaterialApp(
      home: SizedBox(
        width: 400,
        height: 400,
        child: GlobeRegionLayer(
          camera: GlobeCamera(latitude: 45.2, longitude: -0.7, zoom: zoom),
          size: const Size(400, 400),
          onTap: (_) {},
          regions: const [
            GlobeRegion(
              id: _bordeaux,
              label: 'Bordeaux',
              // The region's own point well away from the village, so
              // their names don't compete (a name that would overlap
              // another waits for a closer zoom).
              latitude: 44.0,
              longitude: 1.0,
              radiusKm: 60,
              villages: [
                GlobeVillage(
                  latitude: 45.19788,
                  longitude: -0.76693,
                  label: 'Pauillac',
                ),
              ],
            ),
          ],
        ),
      ),
    );

    testWidgets('village names only close in', (tester) async {
      await tester.pumpWidget(layer(3));
      expect(find.text('Pauillac'), findsNothing);
      await tester.pumpWidget(layer(8));
      expect(find.text('Pauillac'), findsOneWidget);
    });
  });

  group('unplacedLine', () {
    test('quiet count, none when all placed', () {
      expect(unplacedLine(0), isNull);
      expect(unplacedLine(1), '1 wine not on the map yet');
      expect(unplacedLine(3), '3 wines not on the map yet');
    });

    test('no dashes in the copy', () {
      for (final n in [1, 2]) {
        expect(unplacedLine(n), isNot(contains('-')));
        expect(unplacedLine(n), isNot(contains('—')));
      }
    });
  });

  group('My wines region sheet', () {
    Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

    testWidgets('lists the glasses by village, region-wide last', (
      tester,
    ) async {
      final map = MyWinesMap.build([
        _wine('Pichon Baron', estate: 'pichon', year: 2016),
        _wine('Alter Ego', estate: 'palmer', date: DateTime(2026, 11, 20)),
        _wine('Generic', estate: 'nowhere-village'),
      ], _places);
      var opened = false;
      await tester.pumpWidget(
        wrap(
          MyWinesRegionDetail(
            region: _region,
            villages: map.regions[_bordeaux]!,
            onOpenRegion: () => opened = true,
          ),
        ),
      );
      expect(find.text('YOUR GLASSES · FRANCE'), findsOneWidget);
      expect(find.text('Bordeaux'), findsOneWidget);
      expect(find.text('3 wines'), findsOneWidget);
      expect(find.text('MARGAUX-CANTENAC'), findsOneWidget);
      expect(find.text('PAUILLAC'), findsOneWidget);
      expect(find.text('ELSEWHERE IN BORDEAUX'), findsOneWidget);
      expect(find.text('20 November 2026'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('PAUILLAC')).dy,
        lessThan(tester.getTopLeft(find.text('ELSEWHERE IN BORDEAUX')).dy),
      );

      final about = find.textContaining('About Bordeaux');
      await tester.ensureVisible(about);
      await tester.tap(about);
      expect(opened, isTrue);
    });

    testWidgets('one region-wide group needs no heading', (tester) async {
      final map = MyWinesMap.build([
        _wine('Only', estate: 'nowhere-village'),
      ], _places);
      await tester.pumpWidget(
        wrap(
          MyWinesRegionDetail(
            region: _region,
            villages: map.regions[_bordeaux]!,
            onOpenRegion: () {},
          ),
        ),
      );
      expect(find.text('1 wine'), findsOneWidget);
      expect(find.textContaining('ELSEWHERE'), findsNothing);
    });

    testWidgets("a friend's sheet names them; claret, never gold", (
      tester,
    ) async {
      final map = MyWinesMap.build([
        _wine('Pichon', estate: 'pichon'),
      ], _places);
      await tester.pumpWidget(
        wrap(
          MyWinesRegionDetail(
            region: _region,
            villages: map.regions[_bordeaux]!,
            ownerName: 'Elise',
            onOpenRegion: () {},
          ),
        ),
      );
      final eyebrow = tester.widget<Text>(
        find.text("ELISE'S GLASSES · FRANCE"),
      );
      expect(eyebrow.style?.color, AppColors.claret);
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        expect(text.style?.color, isNot(AppColors.gold));
      }
    });
  });
}
