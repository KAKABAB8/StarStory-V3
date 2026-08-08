# 内容与运行时数据约定

`content/` 中的资源是设计定义：舰体基础属性、武器参数、技能描述、敌群预设、地图规则、任务目标和奖励。它们应可复用、可版本控制，并且战斗期间只读。

运行时状态属于 `BattleSession`：生命、护盾、能量、冷却、位置、目标、当前意图、技能充能、生成器计时器和随机数状态。不要直接改写内容定义来记录战斗结果。

推荐的引用链：`MissionDefinition → ScenarioDefinition + EncounterDefinition → FleetPreset / EnemyArchetype → ShipHullDefinition + LoadoutDefinition + AbilityDefinition`。

预设场景使用固定布局和固定种子；随机场景把种子、生成规则和最终生成结果写入战斗记录，以便复现问题。关卡奖励在战斗结束后交给战役层处理，战斗层不直接永久修改舰队档案。
