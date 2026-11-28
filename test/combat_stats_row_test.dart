import 'package:event_bus/event_bus.dart';
import 'package:eyuunapp/view/widgets/StatItem.dart';
import 'package:eyuunapp/view/widgets/cards/CombatStatsRow.dart';
import 'package:eyuuncore/GetIt.dart';
import 'package:eyuuncore/components/Armor.dart';
import 'package:eyuuncore/components/Combat.dart';
import 'package:eyuuncore/components/SkillLearner.dart';
import 'package:eyuuncore/components/health.dart';
import 'package:eyuuncore/components/upgradable.dart';
import 'package:eyuuncore/core/components/standard.dart';
import 'package:eyuuncore/core/repository/TextRepository.dart';
import 'package:eyuuncore/core/services/CharacterService.dart';
import 'package:eyuuncore/core/services/GameObjectService.dart';
import 'package:eyuuncore/core/services/TextService.dart';
import 'package:eyuuncore/core/upgrading/UpgradableInt.dart';
import 'package:eyuuncore/events/EntityUpdatedEvent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxygen/oxygen.dart';

class _GameObjectService implements GameObjectService {
  final Map<String, Entity> entities;

  _GameObjectService(this.entities);

  @override
  Entity? getStatic(String typeId) => entities[typeId];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final translations = {
    'en_us': [
      'Combat stats',
      'Speed',
      'Evasion',
      'Initiative',
      'Natural armor',
      'Worn armor',
      'Melee attack',
      'Ranged attack',
    ],
    'de_de': [
      'Kampfwerte',
      'Geschwindigkeit',
      'Ausweichen',
      'Initiative',
      'Natürliche Rüstung',
      'Getragene Rüstung',
      'Nahkampfangriff',
      'Fernkampfangriff',
    ],
  };

  for (final entry in translations.entries) {
    testWidgets('localizes combat stats and updates armor in ${entry.key}', (
      tester,
    ) async {
      final world = World()
        ..registerComponent(() => CombatComponent())
        ..registerComponent(() => HealthComponent())
        ..registerComponent(() => SkillLearnerComponent())
        ..registerComponent(() => UpgradableComponent())
        ..registerComponent(() => ArmorComponent())
        ..registerComponent(() => StandardComponent());
      final character = world.createEntity()
        ..add<CombatComponent, int>()
        ..add<HealthComponent, int>()
        ..add<SkillLearnerComponent, int>()
        ..add<UpgradableComponent, int>();
      final combat = character.get<CombatComponent>()!;
      final health = character.get<HealthComponent>()!;
      final skillLearner = character.get<SkillLearnerComponent>()!;
      final armor = world.createEntity()..add<ArmorComponent, int>();
      final armorComponent = armor.get<ArmorComponent>()!;
      health.naturalArmor = 2.upgradable..upgrade = 1;
      armorComponent.armorToughness = 4.upgradable..upgrade = 2;

      Entity fightingStyle(String id) {
        final entity = world.createEntity()..add<StandardComponent, String>();
        entity.get<StandardComponent>()!.typeId = id;
        return entity;
      }

      final events = EventBus(sync: true);
      locator.registerSingleton<EventBus>(events);
      locator.registerSingleton<CharacterService>(
        CharacterService()..changeCharacter(character),
      );
      locator.registerSingleton<GameObjectService>(_GameObjectService({
        'fightingstyle_melee': fightingStyle('fightingstyle_melee'),
        'fightingstyle_range': fightingStyle('fightingstyle_range'),
      }));
      final textRepository = TextRepository();
      await tester.runAsync(
        () => textRepository.reloadTexts('data/base/text/${entry.key}.ftl'),
      );
      locator.registerSingleton<TextRepository>(textRepository);
      locator.registerSingleton<TextService>(TextService());
      addTearDown(() {
        events.destroy();
        locator.unregister<TextService>();
        locator.unregister<TextRepository>();
        locator.unregister<GameObjectService>();
        locator.unregister<CharacterService>();
        locator.unregister<EventBus>();
      });

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CombatStatsRow(
            combat: combat,
            health: health,
            skillLearner: skillLearner,
          ),
        ),
      ));

      int statValue(String label) => tester
          .widget<StatItem>(
            find.byWidgetPredicate(
                (widget) => widget is StatItem && widget.label == label),
          )
          .value;

      for (final label in entry.value) {
        expect(find.text(label), findsOneWidget);
      }
      expect(statValue(entry.value[4]), 3);
      expect(statValue(entry.value[5]), 0);

      combat.equipArmor(armor);
      events.fire(EntityUpdatedEvent(character, combat));
      await tester.pump();
      expect(statValue(entry.value[5]), 6);

      health.naturalArmor.upgrade = 3;
      armorComponent.armorToughness.upgrade = 3;
      events.fire(EntityUpdatedEvent(character, health));
      events.fire(EntityUpdatedEvent(armor, armorComponent));
      await tester.pump();
      expect(statValue(entry.value[4]), 5);
      expect(statValue(entry.value[5]), 7);

      combat.unequipArmor();
      events.fire(EntityUpdatedEvent(character, combat));
      await tester.pump();
      expect(statValue(entry.value[5]), 0);
    });
  }
}
