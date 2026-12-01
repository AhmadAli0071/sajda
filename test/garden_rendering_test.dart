import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sajda_dataplus/data/garden_worlds.dart';
import 'package:sajda_dataplus/models/garden.dart';
import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/widgets/garden/garden_painters.dart';
import 'package:sajda_dataplus/widgets/garden/garden_scene.dart';
import 'package:sajda_dataplus/widgets/garden/garden_share.dart';

GardenSceneData _dataFor(
  String worldId, {
  bool complete = false,
  int trees = 6,
  int flowers = 6,
  int birds = 3,
  int animals = 2,
  int fireflies = 5,
}) {
  return GardenSceneData(
    worldId: worldId,
    progress: GardenProgress(
      trees: trees,
      flowers: flowers,
      birds: birds,
      animals: animals,
    ),
    fireflies: fireflies,
    complete: complete,
    stage: complete ? 3 : 2,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final app = AppState();

  setUpAll(() {
    addTearDown(app.dispose);
  });

  group('Garden scene rendering', () {
    test('every garden maps to a distinct themed painter', () {
      final signatures = <String>{};
      for (final world in gardenWorlds) {
        final painter = createGardenPainter(
          _dataFor(world.id),
          fixedPhase: 0.42,
        );
        expect(painter, isA<GardenWorldPainter>());
        expect(painter.theme, same(gardenThemeFor(world.id)));
        signatures.add(
          '${painter.theme.backdrop}|${painter.theme.water}|'
          '${painter.theme.tree}|${painter.theme.bird}|'
          '${painter.theme.animal}',
        );
      }
      expect(signatures.length, gardenWorlds.length);
      expect(
        gardenThemeFor('missing_world'),
        same(gardenThemeFor('oasis_garden')),
      );
    });

    test('painter repaints only when its scene changes', () {
      final painter = createGardenPainter(
        _dataFor('oasis_garden'),
        fixedPhase: 0.42,
      );
      final same = createGardenPainter(
        _dataFor('oasis_garden'),
        fixedPhase: 0.42,
      );
      final changed = createGardenPainter(
        _dataFor('oasis_garden', flowers: 7),
        fixedPhase: 0.42,
      );
      expect(painter.shouldRepaint(same), false);
      expect(painter.shouldRepaint(changed), true);
    });

    testWidgets('every garden builds static scenes without errors', (
      tester,
    ) async {
      for (final world in gardenWorlds) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 360,
                child: GardenScene(
                  world: world,
                  data: _dataFor(
                    world.id,
                    complete: true,
                    trees: world.requiredTrees,
                    flowers: world.requiredFlowers,
                    birds: world.requiredBirds,
                    animals: world.requiredAnimals,
                    fireflies: gardenMaxFireflies,
                  ),
                  animate: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: world.nameEn);
      }
    });

    testWidgets('animated scene runs and static scene stops', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 360,
              child: GardenScene(
                world: gardenWorlds.first,
                data: _dataFor(gardenWorlds.first.id),
                animate: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 360,
              child: GardenScene(
                world: gardenWorlds.first,
                data: _dataFor(gardenWorlds.first.id),
                animate: false,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('scene semantics describe the world', (tester) async {
      final handle = tester.ensureSemantics();
      final world = gardenWorlds[1];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 360,
              child: GardenScene(
                world: world,
                data: _dataFor(world.id),
                animate: false,
              ),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(world.nameEn), findsOneWidget);
      handle.dispose();
    });
  });

  group('Garden export cards', () {
    Future<Uint8List> capture(
      WidgetTester tester,
      Widget card, {
      double ratio = 3,
    }) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox(width: 360, child: card),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(GardenScene), findsOneWidget);

      final bytes = await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: ratio);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data?.buffer.asUint8List();
      });
      expect(bytes, isNotNull);
      return bytes!;
    }

    testWidgets('garden image exports as a 1080 square PNG', (tester) async {
      final world = gardenWorlds[2];
      final bytes = await capture(
        tester,
        GardenImageCard(
          app: app,
          world: world,
          scene: _dataFor(world.id, complete: true),
          completed: true,
        ),
      );
      expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(tester.takeException(), isNull);

      final image = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        return frame.image;
      });
      expect(image!.width, 1080);
      expect(image.height, 1080);
      image.dispose();
    });

    testWidgets('achievement card fits and exports as 1080 square', (
      tester,
    ) async {
      final world = gardenWorlds.first;
      final completion = GardenCompletion(
        worldId: world.id,
        completedAt: DateTime(2026, 10, 28),
        activeDays: 10,
        tasbeehSets: 150,
        bestStreak: 7,
      );
      final bytes = await capture(
        tester,
        GardenAchievementCard(
          app: app,
          world: world,
          scene: _dataFor(world.id, complete: true),
          completion: completion,
          activeDays: 10,
          tasbeehSets: 150,
          bestStreak: 7,
        ),
      );
      expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(tester.takeException(), isNull);

      final image = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        return frame.image;
      });
      expect(image!.width, 1080);
      expect(image.height, 1080);
      image.dispose();

      expect(find.text('Oasis Garden'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('150'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
    });

    testWidgets('fixed-phase export is deterministic', (tester) async {
      final world = gardenWorlds[3];
      final card = GardenImageCard(
        app: app,
        world: world,
        scene: _dataFor(world.id),
        completed: false,
      );
      final first = await capture(tester, card, ratio: 1);
      final second = await capture(tester, card, ratio: 1);
      expect(first, equals(second));
    });

    testWidgets('share sheet switches to the achievement card and previews', (
      tester,
    ) async {
      final world = gardenWorlds.first;
      final scene = _dataFor(world.id, complete: true);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showGardenShareSheet(
                    context: context,
                    app: app,
                    world: world,
                    scene: scene,
                    completion: GardenCompletion(
                      worldId: world.id,
                      completedAt: DateTime(2026, 10, 28),
                      activeDays: 10,
                      tasbeehSets: 150,
                      bestStreak: 7,
                    ),
                    activeDays: 10,
                    tasbeehSets: 150,
                    bestStreak: 7,
                  ),
                  child: const Text('open-share'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open-share'));
      await tester.pumpAndSettle();
      expect(find.text('Share your garden'), findsOneWidget);
      expect(find.text('Full garden image'), findsOneWidget);
      expect(find.text('Achievement card'), findsOneWidget);

      await tester.tap(find.text('Achievement card'));
      await tester.pumpAndSettle();
      expect(find.text('Include my statistics'), findsOneWidget);

      await tester.tap(find.text('Preview & share'));
      await tester.pumpAndSettle();

      expect(find.text('Share your garden'), findsNothing);
      expect(find.text('Share Image'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Share Image'), findsNothing);
    });
  });
}
