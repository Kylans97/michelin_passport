import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/auth/widgets/login_backdrop.dart';

Set<String> _shownPhotos(WidgetTester tester) => tester
    .widgetList<Image>(find.byType(Image))
    .map((i) => (i.image as AssetImage).assetName)
    .toSet();

Widget _host({bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: const LoginBackdrop(),
  ),
);

void main() {
  setUp(() => LoginBackdrop.motion = true);
  tearDown(() => LoginBackdrop.motion = false);

  testWidgets('starts on the first pour, alone', (tester) async {
    await tester.pumpWidget(_host());
    expect(_shownPhotos(tester), {LoginBackdrop.photos.first});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dissolves into the next photograph near the end of a hold', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    final intoFade = LoginBackdrop.hold - LoginBackdrop.dissolve ~/ 2;
    await tester.pump(intoFade);
    expect(_shownPhotos(tester), {
      LoginBackdrop.photos[0],
      LoginBackdrop.photos[1],
    });
    await tester.pump(LoginBackdrop.dissolve);
    expect(_shownPhotos(tester), {LoginBackdrop.photos[1]});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('loops back to the first photograph', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pump(LoginBackdrop.hold * LoginBackdrop.photos.length);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shownPhotos(tester), {LoginBackdrop.photos.first});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('stands still with Reduce Motion on', (tester) async {
    await tester.pumpWidget(_host(reduceMotion: true));
    await tester.pump(LoginBackdrop.hold * 2);
    expect(_shownPhotos(tester), {LoginBackdrop.photos.first});
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('is hidden from screen readers', (tester) async {
    await tester.pumpWidget(_host(reduceMotion: true));
    expect(
      find.descendant(
        of: find.byType(LoginBackdrop),
        matching: find.byType(ExcludeSemantics),
      ),
      findsWidgets,
    );
  });
}
