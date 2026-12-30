using System;

public enum ManalabRegion
{
    Town,
    ResourceField,
    Dungeon,
    Ending
}

public enum ManalabMechanismPath
{
    None,
    Repaired,
    Broken
}

/// <summary>Deterministic, presentation-independent rules for the local Manalab vertical slice.</summary>
public sealed class LocalDemoFlow
{
    public ManalabRegion Region { get; private set; }
    public ManalabMechanismPath MechanismPath { get; private set; }
    public bool QuestAccepted { get; private set; }
    public bool FieldObserved { get; private set; }
    public bool SampleRecovered { get; private set; }
    public bool FieldEvidenceRecovered { get; private set; }
    public bool DungeonObserved { get; private set; }
    public bool DungeonEvidenceRecovered { get; private set; }
    public bool ManaAnomalyFound { get; private set; }
    public bool EndingStarted { get; private set; }
    public bool CombatActive { get; private set; }
    public bool CombatCompleted { get; private set; }
    public bool MonsterObserved { get; private set; }
    public bool EscapeRouteOpened { get; private set; }
    public int ActiveMember { get; private set; }
    public int Round { get; private set; }
    public int ActionPoints { get; private set; }
    public int EnemyHP { get; private set; }
    public int PartyHP { get; private set; }
    public int EnemyTurns { get; private set; }
    public int Coins { get; private set; }
    public int Supplies { get; private set; }
    public float MovementLeft { get { return Movement.MovementLeftMeters; } }
    public string LastMessage { get; private set; }
    public LocalDemoMovement Movement { get; private set; }
    public float[] EnemyDistances { get { return new[] { GetEnemyDistance(0), GetEnemyDistance(1), GetEnemyDistance(2) }; } }
    public float GetEnemyDistance(int member) { return Movement.DistanceToEnemy(member); }
    public float GetMemberX(int member) { return Movement.GetX(member); }
    public float GetMemberY(int member) { return Movement.GetY(member); }

    public LocalDemoFlow()
    {
        Region = ManalabRegion.Town;
        MechanismPath = ManalabMechanismPath.None;
        Coins = 18;
        PartyHP = 24;
        Movement = new LocalDemoMovement();
        LastMessage = "抵达边境小镇。先和居民交谈，了解采集地的委托。";
    }

    public bool SpeakGuild()
    {
        if (Region != ManalabRegion.Town) return Fail("协会柜台只在镇上。" );
        LastMessage = QuestAccepted
            ? "协会柜员登记了居民的安全调查委托。协会负责协调任务与记录，不替委托人决定调查结果。"
            : "协会柜员说明：周边居民的委托可以登记，调查结果由承接队伍如实带回。";
        return true;
    }

    public bool SpeakSmith()
    {
        if (Region != ManalabRegion.Town) return Fail("铁匠铺只在镇上。" );
        LastMessage = "铁匠可以出售基础急救包；队伍需要主动使用，物品不会自行触发。";
        return true;
    }
    public bool AcceptResidentQuest()
    {
        if (Region != ManalabRegion.Town) return Fail("居民目前不在这里。" );
        if (QuestAccepted) return Fail("居民委托已记录：调查采集地安全，带回样本与现场记录。" );
        QuestAccepted = true;
        LastMessage = "居民委托已接取：谨慎调查资源采集地，回收一份样本与可核对的现场证据。";
        return true;
    }

    public bool BuySupply()
    {
        if (Region != ManalabRegion.Town) return Fail("铁匠铺只在镇上。" );
        const int price = 6;
        if (Coins < price) return Fail("金币不足，无法购买基础急救包。" );
        Coins -= price;
        Supplies++;
        LastMessage = "购买了基础急救包。它只用于主动使用，不会自行触发。";
        return true;
    }

    public bool EnterResourceArea()
    {
        if (Region != ManalabRegion.Town) return Fail("现在无法从这里前往采集地。" );
        if (!QuestAccepted) return Fail("先接取居民委托，再离开小镇。" );
        Region = ManalabRegion.ResourceField;
        LastMessage = "来到镇外采集地。先观察痕迹，再判断是否回收样本。";
        return true;
    }

    public bool ObserveField()
    {
        if (Region != ManalabRegion.ResourceField) return Fail("这里不是采集地。" );
        FieldObserved = true;
        LastMessage = "观察到被压弯的草茎、散落的矿屑与几处不同方向的足迹；暂时无法判断成因。";
        return true;
    }

    public bool RecoverSample()
    {
        if (Region != ManalabRegion.ResourceField || !FieldObserved) return Fail("先仔细观察采集地，再取样。" );
        if (SampleRecovered) return Fail("采集地样本已妥善封存。" );
        SampleRecovered = true;
        LastMessage = "回收了少量矿物与植被样本。没有对水晶进行触发、施法或破坏。";
        return true;
    }

    public bool RecoverFieldEvidence()
    {
        if (Region != ManalabRegion.ResourceField || !FieldObserved) return Fail("先观察现场，才能记录可核对的证据。" );
        if (FieldEvidenceRecovered) return Fail("采集地现场记录已经整理。" );
        FieldEvidenceRecovered = true;
        LastMessage = "记录了足迹间距、矿屑位置和环境读数，作为居民委托的现场证据。";
        return true;
    }

    public bool BeginEncounter()
    {
        if (Region != ManalabRegion.ResourceField || !SampleRecovered || !FieldEvidenceRecovered)
            return Fail("先完成采集地观察、样本回收与现场记录。" );
        if (CombatActive) return Fail("遭遇已经开始。" );
        if (CombatCompleted) return Fail("这次遭遇已经结束。" );
        CombatActive = true;
        CombatCompleted = false;
        ActiveMember = 0;
        Round = 1;
        ActionPoints = 1;

        EnemyHP = 12;
        PartyHP = Math.Max(1, PartyHP);
        EnemyTurns = 0;
        MonsterObserved = false;
        EscapeRouteOpened = false;
        Movement = new LocalDemoMovement();
        Movement.BeginTurn(0);
        LastMessage = "一只具有领地警觉性的林地魔物挡住去路。每名队员每轮各有 1 点行动；可观察、移动、攻击、操作或用物品。";
        return true;
    }

    public bool MoveCurrentMember(float deltaX, float deltaY)
    {
        if (!CombatActive) return Fail("当前没有进行中的遭遇。" );
        if (!Movement.MoveBy(deltaX, deltaY)) return Fail("移动超出本行动移动力或地图边界；位置与剩余移动力不变。" );
        LastMessage = "队员" + (ActiveMember + 1) + "移动了 " + Movement.LastMovedDistanceMeters.ToString("0.00") + " 米。";
        return true;
    }

    public bool MoveCurrentMember(float meters)
    {
        if (!CombatActive) return Fail("当前没有进行中的遭遇。" );
        if (meters <= 0f || meters > MovementLeft + 0.0001f) return Fail("移动超出本行动的剩余移动力。" );
        float dx = Movement.EnemyX - Movement.GetX(ActiveMember);
        float dy = Movement.EnemyY - Movement.GetY(ActiveMember);
        float distance = (float)Math.Sqrt(dx * dx + dy * dy);
        if (distance <= .0001f) return Fail("已经到达目标附近。" );
        return MoveCurrentMember(dx / distance * meters, dy / distance * meters);
    }

    public bool SetCombatMoveTarget(float worldX, float worldY)
    {
        if (!CombatActive) return Fail("当前没有进行中的遭遇。" );
        if (!Movement.SetTarget(worldX, worldY)) return Fail("目标超出场地边界。" );
        LastMessage = "移动目标已设定。";
        return true;
    }

    public float AdvanceCombatMovement(float deltaTime, float directionX, float directionY)
    {
        if (!CombatActive) return 0f;
        float moved = Movement.Advance(deltaTime, directionX, directionY);
        if (moved > 0f) LastMessage = "队员" + (ActiveMember + 1) + "移动了 " + moved.ToString("0.00") + " 米。";
        return moved;
    }

    public bool AttackCurrentMember()
    {
        if (!CanAct()) return false;
        if (GetEnemyDistance(ActiveMember) > LocalDemoMovement.AttackRangeMeters)
            return Fail("目标超出近战距离（2.2 米）；移动靠近后再攻击，行动点不会损失。" );
        EnemyHP = Math.Max(0, EnemyHP - 3);
        string name = "队员" + (ActiveMember + 1);
        if (EnemyHP == 0)
        {
            CombatActive = false;
            CombatCompleted = true;
            ActionPoints = 0;
            LastMessage = name + "的攻击使魔物退开。遭遇结束；没有追击。";
            return true;
        }
        LastMessage = name + "完成一次近身攻击。魔物状态 " + EnemyHP + "/12。";
        SpendAction();
        return true;
    }

    public bool InspectCurrentMember()
    {
        if (!CanAct()) return false;
        if (GetEnemyDistance(ActiveMember) > LocalDemoMovement.InspectRangeMeters) return Fail("距离太远，无法观察魔物的动作。" );
        MonsterObserved = true;
        LastMessage = "队员" + (ActiveMember + 1) + "观察到魔物主要是在守护狭窄通路，并未主动追击远处目标。";
        SpendAction();
        return true;
    }

    public bool OperateEscapeRoute()
    {
        if (!CanAct()) return false;
        if (GetEnemyDistance(ActiveMember) > LocalDemoMovement.OperateRangeMeters) return Fail("需要先靠近倒木（5 米内）才能清出侧向退路。" );
        EscapeRouteOpened = true;
        LastMessage = "队员" + (ActiveMember + 1) + "挪开倒木，打开了绕行退路；不必击杀魔物也能安全撤离。";
        SpendAction();
        return true;
    }

    public bool UseSupplyCurrentMember()
    {
        if (!CanAct()) return false;
        if (Supplies <= 0) return Fail("没有可用的急救包。" );
        if (PartyHP >= 24) return Fail("队伍状态良好，暂时不需要使用急救包。" );
        Supplies--;
        PartyHP = Math.Min(24, PartyHP + 6);
        LastMessage = "队员" + (ActiveMember + 1) + "主动使用急救包，队伍状态恢复。";
        SpendAction();
        return true;
    }

    public bool EndCurrentAction()
    {
        if (!CanAct()) return false;
        LastMessage = "队员" + (ActiveMember + 1) + "结束本次行动。";
        SpendAction();
        return true;
    }

    public bool EnterDungeon()
    {
        if (Region != ManalabRegion.ResourceField || !QuestAccepted || !SampleRecovered || !FieldEvidenceRecovered || !CombatCompleted)
            return Fail("需要先完成采集地调查，并结束遭遇后再进入地下遗迹。" );
        Region = ManalabRegion.Dungeon;
        LastMessage = "进入地下遗迹外层。可以继续观察，并选择修理或破坏机关中的一种方式。";
        return true;
    }

    public bool ObserveDungeon()
    {
        if (Region != ManalabRegion.Dungeon) return Fail("这里不是地下遗迹。" );
        DungeonObserved = true;
        LastMessage = "观察到一处卡住的旧式导流机构、擦痕与微弱波动的环境 Mana 密度；队员精神状态另行记录。没有可确认的解释，也没有触发水晶。";
        return true;
    }

    public bool RepairMechanism()
    {
        if (Region != ManalabRegion.Dungeon || !DungeonObserved) return Fail("先调查机关结构，再尝试修理。" );
        if (MechanismPath != ManalabMechanismPath.None) return Fail("已经选择了一种机关处理路径。" );
        MechanismPath = ManalabMechanismPath.Repaired;
        LastMessage = "修理路径：重新扣合松脱的连杆，机关缓慢复位，通道以较低噪声打开。";
        return true;
    }

    public bool BreakMechanism()
    {
        if (Region != ManalabRegion.Dungeon || !DungeonObserved) return Fail("先调查机关，再决定是否破坏卡死部件。" );
        if (MechanismPath != ManalabMechanismPath.None) return Fail("已经选择了一种机关处理路径。" );
        MechanismPath = ManalabMechanismPath.Broken;
        LastMessage = "破坏路径：卸下卡死的挡片，通道立即打开，但留下明显的新缺口与碎屑。";
        return true;
    }

    public bool RecoverDungeonEvidence()
    {
        if (Region != ManalabRegion.Dungeon || MechanismPath == ManalabMechanismPath.None)
            return Fail("先通过修理或破坏其中一种路径打开机关。" );
        if (DungeonEvidenceRecovered) return Fail("遗迹证据已经封存。" );
        DungeonEvidenceRecovered = true;
        LastMessage = MechanismPath == ManalabMechanismPath.Repaired
            ? "在安静打开的通道后回收了带有擦痕的碎片与记录。"
            : "在破坏后打开的通道后回收了挡片碎屑与记录，缺口特征也已留档。";
        return true;
    }

    public bool TriggerManaAnomaly()
    {
        if (Region != ManalabRegion.Dungeon || !QuestAccepted || !SampleRecovered || !FieldEvidenceRecovered || !CombatCompleted ||
            MechanismPath == ManalabMechanismPath.None || !DungeonEvidenceRecovered)
            return Fail("目前的样本、现场记录和遗迹证据还不足以触发完整的异常演出。" );
        if (ManaAnomalyFound) return Fail("异常已经出现。" );
        ManaAnomalyFound = true;
        LastMessage = "回收样本与证据后，环境 Mana 读数出现无法解释的偏移。环境读数与队伍精神状态分开记录；不将其误判为水晶自行施法。";
        return true;
    }

    public bool StartEnding()
    {
        if (!ManaAnomalyFound || Region != ManalabRegion.Dungeon) return Fail("终幕尚未触发。" );
        EndingStarted = true;
        Region = ManalabRegion.Ending;
        LastMessage = string.Empty;
        return true;
    }

    private bool CanAct()
    {
        if (!CombatActive) return Fail("当前没有进行中的遭遇。" );
        if (ActionPoints < 1) return Fail("这名队员本轮的行动点已经用完。" );
        return true;
    }

    private void SpendAction()
    {
        ActionPoints = 0;
        if (ActiveMember < 2)
        {
            ActiveMember++;
            ActionPoints = 1;
            Movement.BeginTurn(ActiveMember);
            LastMessage += " 轮到队员" + (ActiveMember + 1) + "。";
            return;
        }

        EnemyTurn();
    }

    private void EnemyTurn()
    {
        EnemyTurns++;
        Movement.MoveEnemyTowardClosest(.75f);
        float closest = Math.Min(EnemyDistances[0], Math.Min(EnemyDistances[1], EnemyDistances[2]));
        if (closest <= 2.5f) PartyHP = Math.Max(1, PartyHP - 2);

        if ((MonsterObserved && EscapeRouteOpened && EnemyTurns >= 2) || EnemyTurns >= 5)
        {
            CombatActive = false;
            CombatCompleted = true;
            ActionPoints = 0;
            LastMessage = "魔物从侧路退回林地深处，遭遇结束。队伍不必击杀它，也可继续调查。";
            return;
        }

        Round++;
        ActiveMember = 0;
        ActionPoints = 1;
        Movement.BeginTurn(0);
        LastMessage = "魔物完成一次行动（第 " + EnemyTurns + " 次）。轮到队伍第 " + Round + " 轮；三名队员各有 1 点行动。";
    }

    private bool Fail(string message)
    {
        LastMessage = message;
        return false;
    }
}









