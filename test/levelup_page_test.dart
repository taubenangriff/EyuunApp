import 'package:event_bus/event_bus.dart';
import 'package:eyuunapp/view/pages/LevelupPage.dart';
import 'package:eyuunapp/view/widgets/DiceIcon.dart';
import 'package:eyuunapp/view/widgets/ItemWheel.dart';
import 'package:eyuuncore/GetIt.dart';
import 'package:eyuuncore/components/Attributes.dart';
import 'package:eyuuncore/components/health.dart';
import 'package:eyuuncore/components/upgradable.dart';
import 'package:eyuuncore/components/upgrade/HealthUpgrade.dart';
import 'package:eyuuncore/controller/AttributesUpgradeController.dart';
import 'package:eyuuncore/controller/HealthLevelupController.dart';
import 'package:eyuuncore/controller/LevelController.dart';
import 'package:eyuuncore/core/components/EntityExtensions.dart';
import 'package:eyuuncore/core/components/standard.dart';
import 'package:eyuuncore/core/services/CharacterService.dart';
import 'package:eyuuncore/core/services/GameObjectService.dart';
import 'package:eyuuncore/core/services/TextService.dart';
import 'package:eyuuncore/core/services/WorldManager.dart';
import 'package:eyuuncore/core/upgrading/UpgradableInt.dart';
import 'package:eyuuncore/enums/dice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxygen/oxygen.dart';

class _TextService implements TextService {
  @override
  String getText(String key, {List<String> formatArgs = const []}) {
    if (formatArgs.isNotEmpty) return '$key:${formatArgs.join(",")}';
    return switch (key) {
      'uitext_next' => 'Next',
      'uitext_levelup_complete' => 'Complete',
      'uitext_levelup_health_roll' => 'Roll',
      'uitext_levelup_health_maximum' => 'Maximum',
      _ => key,
    };
  }

  @override
  String getTextFromEntity(Entity? entity,
          {List<String> formatArgs = const []}) =>
      entity!.getTypeId();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _GameObjectService implements GameObjectService {
  final Entity upgrade;
  _GameObjectService(this.upgrade);

  @override
  Entity? createInstance(String typeId) =>
      typeId == 'levelup_health_upgrade' ? upgrade : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WorldManager implements WorldManager {
  @override
  void execute() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LevelController implements LevelController {
  int rollbacks = 0;

  @override
  void leveldown() => rollbacks++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('health dice fall back to committed attributes after cancelling a draft',
      () {
    final world = World()
      ..registerComponent(() => AttributesComponent())
      ..registerComponent(() => StandardComponent());
    final character = world.createEntity()..add<AttributesComponent, int>();
    final attributes = character.get<AttributesComponent>()!
      ..maxDiceIncreases = 2.upgradable;
    for (final (id, dice) in [
      ('baseSkill_Courage', Dice.d4),
      ('baseSkill_Constitution', Dice.d4),
      ('baseSkill_Strength', Dice.d6),
    ]) {
      final stat = world.createEntity()..add<StandardComponent, String>();
      stat.get<StandardComponent>()!.typeId = id;
      attributes.statValues.add(AttributeEntry(stat, dice));
    }
    final draft = AttributesUpgradeController(character);
    final health = HealthLevelupController(
      character,
      attributeEntries: () => draft.statValues,
    );
    final committedHealth = HealthLevelupController(character);

    expect(health.getHealthIncrease(), 4);
    draft.increase('baseSkill_Constitution');
    health.refresh();
    committedHealth.refresh();
    expect(health.getHealthIncrease(), 6);
    expect(committedHealth.getHealthIncrease(), 4);
    draft.cancel();
    health.refresh();
    expect(health.getHealthIncrease(), 4);
  });

  testWidgets('health uses staged dice for preview, roll limits and acceptance',
      (tester) async {
    final world = World()
      ..registerComponent(() => AttributesComponent())
      ..registerComponent(() => HealthComponent())
      ..registerComponent(() => UpgradableComponent())
      ..registerComponent(() => StandardComponent())
      ..registerComponent(() => HealthUpgradeComponent());
    final character = world.createEntity()
      ..add<AttributesComponent, int>()
      ..add<HealthComponent, int>()
      ..add<UpgradableComponent, int>();
    final attributes = character.get<AttributesComponent>()!
      ..maxDiceIncreases = 2.upgradable;
    for (final (id, dice) in [
      ('baseSkill_Courage', Dice.d4),
      ('baseSkill_Constitution', Dice.d4),
      ('baseSkill_Strength', Dice.d6),
    ]) {
      final stat = world.createEntity()..add<StandardComponent, String>();
      stat.get<StandardComponent>()!.typeId = id;
      attributes.statValues.add(AttributeEntry(stat, dice));
    }
    final health = character.get<HealthComponent>()!
      ..hitpoints = 10
      ..maxHitpoints = 10.upgradable;
    final upgrade = world.createEntity()..add<HealthUpgradeComponent, int>();
    final events = EventBus(sync: true);
    final levelController = _LevelController();
    locator.registerSingleton<EventBus>(events);
    locator.registerSingleton<CharacterService>(
      CharacterService()..changeCharacter(character),
    );
    locator.registerSingleton<TextService>(_TextService());
    locator.registerSingleton<GameObjectService>(_GameObjectService(upgrade));
    locator.registerSingleton<WorldManager>(_WorldManager());
    addTearDown(() {
      events.destroy();
      locator.unregister<WorldManager>();
      locator.unregister<GameObjectService>();
      locator.unregister<TextService>();
      locator.unregister<CharacterService>();
      locator.unregister<EventBus>();
    });

    await tester.pumpWidget(MaterialApp(
      home: LevelupPage(levelController: levelController),
    ));

    final constitutionRow = find
        .ancestor(
          of: find.text('baseSkill_Constitution'),
          matching: find.byType(Row),
        )
        .first;
    await tester.tap(find.descendant(
      of: constitutionRow,
      matching: find.byIcon(Icons.keyboard_arrow_right_rounded),
    ));
    await tester.pump();
    expect(attributes.getStatEntry('baseSkill_Constitution')!.dice, Dice.d4);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('uitext_levelup_health_gain:6'), findsOneWidget);
    final dice = tester.widgetList<DiceIcon>(find.byType(DiceIcon)).toList();
    expect(dice.map((item) => item.type), [Dice.d4, Dice.d6, Dice.d6]);
    expect(dice[1].size, 64);

    await tester.tap(find.text('Roll'));
    await tester.pump();
    final wheel = tester.widget<ItemWheel>(find.byType(ItemWheel));
    expect(wheel.maxValue, 12);
    wheel.valueCallback!(12);
    await tester.pump();
    expect(find.text('uitext_levelup_health_gain:12'), findsOneWidget);

    await tester.tap(find.text('Complete'));
    await tester.pump();
    expect(attributes.getStatEntry('baseSkill_Constitution')!.dice, Dice.d6);
    expect(upgrade.get<HealthUpgradeComponent>()!.maxHitpointsUpgrade, 12);
    expect(health.hitpoints, 22);
    expect(character.get<UpgradableComponent>()!.appliedCreatedUpgrades,
        contains(upgrade));
    expect(levelController.rollbacks, 0);
  });
}
