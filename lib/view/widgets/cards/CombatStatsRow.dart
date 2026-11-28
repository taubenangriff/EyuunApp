import 'dart:async';

import 'package:event_bus/event_bus.dart';
import 'package:eyuunapp/view/widgets/EyuunWidgets.dart';
import 'package:eyuuncore/components/Armor.dart';
import 'package:eyuuncore/components/Combat.dart';
import 'package:eyuuncore/components/SkillLearner.dart';
import 'package:eyuuncore/components/health.dart';
import 'package:eyuuncore/components/upgradable.dart';
import 'package:eyuuncore/controller/SkillcheckController.dart';
import 'package:eyuuncore/GetIt.dart';
import 'package:eyuuncore/core/services/CharacterService.dart';
import 'package:eyuuncore/core/services/GameObjectService.dart';
import 'package:eyuuncore/core/services/TextService.dart';
import 'package:eyuuncore/events/EntityUpdatedEvent.dart';
import 'package:flutter/material.dart';

import 'package:eyuunapp/view/widgets/StatItem.dart';

class CombatStatsRow extends StatefulWidget {
  final CombatComponent combat;
  final HealthComponent health;
  final SkillLearnerComponent skillLearner;

  const CombatStatsRow({
    super.key,
    required this.combat,
    required this.health,
    required this.skillLearner,
  });

  @override
  State<CombatStatsRow> createState() => _CombatStatsRowState();
}

class _CombatStatsRowState extends State<CombatStatsRow> {
  late final StreamSubscription<EntityUpdatedEvent> _updates;

  @override
  void initState() {
    super.initState();
    _updates = locator<EventBus>().on<EntityUpdatedEvent>().listen((event) {
      final character = locator<CharacterService>().character;
      if ((event.entity == character &&
              (event.component is CombatComponent ||
                  event.component is HealthComponent ||
                  event.component is UpgradableComponent ||
                  event.component is SkillLearnerComponent)) ||
          (event.entity == widget.combat.armor &&
              (event.component is ArmorComponent ||
                  event.component is UpgradableComponent))) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _updates.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final combat = widget.combat;
    final controller = SkillcheckController(widget.skillLearner);
    final textService = locator<TextService>();
    var combatMelee =
        locator<GameObjectService>().getStatic("fightingstyle_melee");
    var combatRange =
        locator<GameObjectService>().getStatic("fightingstyle_range");

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
            alignment: Alignment.center,
            child: Text(
              textService.getText('uitext_combat_stats'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            )),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 64,
          runSpacing: 32,
          children: [
            StatItem(
              icon: Icons.directions_run,
              label: textService.getText('uitext_combat_speed'),
              value: combat.speed.current,
            ),
            StatItem(
              icon: Icons.shield_outlined,
              label: textService.getText('uitext_evasion'),
              value: combat.evasion.current,
            ),
            StatItem(
              icon: Icons.flash_on,
              label: textService.getText('uitext_combat_initiative'),
              value: combat.initiative.current,
            ),
            StatItem(
              icon: Icons.shield,
              label:
                  textService.getText('uitext_initattributes_stat_natural_armor'),
              value: widget.health.naturalArmor.current,
            ),
            StatItem(
              icon: Icons.shield_outlined,
              label: textService.getText('uitext_combat_worn_armor'),
              value:
                  combat.armor?.get<ArmorComponent>()?.armorToughness.current ??
                      0,
            ),
            if (combatMelee != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    textService.getText('uitext_combat_melee_attack'),
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey.shade400,
                    ),
                  ),
                  EyuunWidgets.spacerHorizontal(),
                  EyuunWidgets.circularFloatingActionButton(
                      addDeco: true,
                      radius: 46.0,
                      text: "${controller.getActiveTalentSkill(combatMelee)}")
                ],
              ),
            if (combatRange != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    textService.getText('uitext_combat_ranged_attack'),
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey.shade400,
                    ),
                  ),
                  EyuunWidgets.spacerHorizontal(),
                  EyuunWidgets.circularFloatingActionButton(
                      addDeco: true,
                      radius: 46.0,
                      text: "${controller.getActiveTalentSkill(combatRange)}")
                ],
              )
          ],
        )
      ],
    );
  }
}
