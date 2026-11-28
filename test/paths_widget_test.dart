import 'package:event_bus/event_bus.dart';
import 'package:eyuunapp/view/decoration/ArtDecoBoxDecoration.dart';
import 'package:eyuunapp/view/enum/PathTypeColorExtension.dart';
import 'package:eyuunapp/view/widgets/cards/PathsWidget.dart';
import 'package:eyuuncore/GetIt.dart';
import 'package:eyuuncore/components/CharacterBase.dart';
import 'package:eyuuncore/components/CharacterPath.dart';
import 'package:eyuuncore/components/Path.dart';
import 'package:eyuuncore/components/feature/LevelFeature.dart';
import 'package:eyuuncore/components/feature/PathFeature.dart';
import 'package:eyuuncore/components/upgradable.dart';
import 'package:eyuuncore/components/upgrade/CharacterPathUpgrade.dart';
import 'package:eyuuncore/controller/LevelController.dart';
import 'package:eyuuncore/core/components/standard.dart';
import 'package:eyuuncore/core/services/CharacterService.dart';
import 'package:eyuuncore/core/services/TextService.dart';
import 'package:eyuuncore/core/services/WorldManager.dart';
import 'package:eyuuncore/enums/PathType.dart';
import 'package:eyuuncore/events/EntityUpdatedEvent.dart';
import 'package:eyuuncore/system/upgradeSystem.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxygen/oxygen.dart';

class _TextService implements TextService {
  @override
  String getTextFromEntity(Entity? entity,
          {List<String> formatArgs = const []}) =>
      'Test path';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('fills the whole path card proportionally to progress', (
    tester,
  ) async {
    final world = World()
      ..registerComponent(() => CharacterPathComponent())
      ..registerComponent(() => UpgradableComponent())
      ..registerComponent(() => PathComponent())
      ..registerComponent(() => StandardComponent());
    final character = world.createEntity()
      ..add<CharacterPathComponent, int>()
      ..add<UpgradableComponent, int>();
    final path = world.createEntity()..add<PathComponent, int>();
    final firstStep = world.createEntity()..add<StandardComponent, String>();
    final secondStep = world.createEntity()..add<StandardComponent, String>();
    firstStep.get<StandardComponent>()!.typeId = 'first';
    secondStep.get<StandardComponent>()!.typeId = 'second';
    final pathComponent = path.get<PathComponent>()!
      ..pickableSteps = [firstStep, secondStep];
    final paths = character.get<CharacterPathComponent>()!
      ..chosenPaths = [path];
    final events = EventBus(sync: true);
    locator.registerSingleton<EventBus>(events);
    locator.registerSingleton<PathFeatureComponent>(PathFeatureComponent());
    locator.registerSingleton<CharacterService>(
      CharacterService()..changeCharacter(character),
    );
    locator.registerSingleton<TextService>(_TextService());
    addTearDown(() {
      events.destroy();
      locator.unregister<TextService>();
      locator.unregister<CharacterService>();
      locator.unregister<PathFeatureComponent>();
      locator.unregister<EventBus>();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PathsWidget()),
      ),
    );
    expect(paths.chosenPaths, hasLength(1));
    expect(find.text('Test path'), findsOneWidget);

    final fill = find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox &&
          widget.color == PathType.Fighter.color.withOpacity(0.35),
    );
    final card = find.ancestor(
      of: fill,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.position == DecorationPosition.foreground &&
            widget.decoration is ArtDecoBoxDecoration,
      ),
    );

    void expectProgress(double fraction, String count) {
      final fillRect = tester.getRect(fill);
      final cardRect = tester.getRect(card);
      expect(fillRect.left, cardRect.left);
      expect(fillRect.top, cardRect.top);
      expect(fillRect.height, cardRect.height);
      expect(fillRect.width, closeTo(cardRect.width * fraction, 0.01));
      expect(find.text(count), findsOneWidget);
      expect(
        tester.getCenter(find.text(count)).dx,
        closeTo(fillRect.right, 0.01),
      );
    }

    expectProgress(0, '0');
    paths.chosenPathSteps.add(firstStep);
    events.fire(EntityUpdatedEvent(character, paths));
    await tester.pump();
    expectProgress(0.5, '1');
    paths.chosenPathSteps.add(secondStep);
    events.fire(EntityUpdatedEvent(character, paths));
    await tester.pump();
    expectProgress(1, '2');
    pathComponent.pickableSteps.clear();
    events.fire(EntityUpdatedEvent(character, paths));
    await tester.pump();
    expectProgress(0, '0');
  });

  testWidgets('refreshes paths when the character receives a level upgrade', (
    tester,
  ) async {
    final events = EventBus();
    final world = WorldManager();
    locator.registerSingleton<EventBus>(events);
    locator.registerSingleton<WorldManager>(world);
    locator.registerSingleton<PathFeatureComponent>(PathFeatureComponent());
    final characterService = CharacterService();
    locator.registerSingleton<CharacterService>(characterService);

    world.registerComponent<CharacterBaseComponent, int>(
      CharacterBaseComponent.propertyName,
      CharacterBaseComponent.new,
    );
    world.registerComponent<CharacterPathComponent, int>(
      CharacterPathComponent.propertyName,
      CharacterPathComponent.new,
    );
    world.registerComponent<UpgradableComponent, int>(
      UpgradableComponent.propertyName,
      UpgradableComponent.new,
    );
    world.registerComponent<CharacterPathUpgradeComponent, int>(
      CharacterPathUpgradeComponent.propertyName,
      CharacterPathUpgradeComponent.new,
    );
    world.registerUpgrade(
      (component) => (component as CharacterPathComponent).pathCapacity,
      (component) =>
          (component as CharacterPathUpgradeComponent).pathCapacityUpgrade,
      CharacterPathComponent.propertyName,
      CharacterPathUpgradeComponent.propertyName,
    );
    world.world.registerSystem(UpgradeSystem());
    world.init();

    final character = world.world.createEntity()
      ..add<CharacterBaseComponent, int>()
      ..add<CharacterPathComponent, int>()
      ..add<UpgradableComponent, int>();
    characterService.changeCharacter(character);
    final paths = character.get<CharacterPathComponent>()!;
    final upgrade = world.staticWorld.createEntity()
      ..add<CharacterPathUpgradeComponent, int>();
    upgrade.get<CharacterPathUpgradeComponent>()!.pathCapacityUpgrade = 1;
    locator.registerSingleton<LevelFeatureComponent>(
      LevelFeatureComponent()..levels = [upgrade],
    );

    addTearDown(() {
      events.destroy();
      locator.unregister<LevelFeatureComponent>();
      locator.unregister<CharacterService>();
      locator.unregister<PathFeatureComponent>();
      locator.unregister<WorldManager>();
      locator.unregister<EventBus>();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: PathsWidget()),
        ),
      ),
    );
    expect(find.text("'+ Add new Path'"), findsNothing);

    final otherCharacter = world.world.createEntity();
    paths.pathCapacity.base = 1;
    events.fire(EntityUpdatedEvent(otherCharacter, paths));
    await tester.pump();
    expect(find.text("'+ Add new Path'"), findsNothing);
    paths.pathCapacity.base = 0;

    LevelController(character).levelup();
    expect(paths.pathCapacity.current, 1);
    await tester.pump();
    expect(find.text("'+ Add new Path'"), findsOneWidget);

    paths.pathCapacity.upgrade = 0;
    events.fire(EntityUpdatedEvent(character, paths));
    await tester.pump();
    expect(find.text("'+ Add new Path'"), findsNothing);

    await tester.pumpWidget(const SizedBox());
    events.fire(EntityUpdatedEvent(character, paths));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
