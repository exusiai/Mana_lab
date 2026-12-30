using System;

public static class LocalDemoFlowTests
{
    public static void Run(Action<bool, string> assert)
    {
        TestProgressionGates(assert);
        TestRepairedVictoryAndEnding(assert);
        TestBrokenEscapeAndEnding(assert);
        TestFiveRoundFallback(assert);
        TestSupplyBoundaries(assert);
    }

    private static void TestProgressionGates(Action<bool, string> assert)
    {
        var flow = new LocalDemoFlow();
        Check(assert, flow.Region == ManalabRegion.Town, "Local flow starts in town");
        Check(assert, !flow.EnterResourceArea() && flow.Region == ManalabRegion.Town,
            "Cannot leave town before accepting the commission");
        Check(assert, !flow.RecoverSample() && !flow.SampleRecovered,
            "Cannot collect a sample before observing the field");
        Check(assert, !flow.BeginEncounter() && !flow.CombatActive,
            "Cannot begin combat before collecting the sample and evidence");
        Check(assert, !flow.EnterDungeon() && flow.Region == ManalabRegion.Town,
            "Cannot enter the dungeon before the encounter");
    }

    private static void TestRepairedVictoryAndEnding(Action<bool, string> assert)
    {
        LocalDemoFlow flow = PrepareEncounter(true);
        Check(assert, !flow.AttackCurrentMember() && flow.ActionPoints == 1 && flow.EnemyHP == 12,
            "Out-of-range attack rejection preserves action points and enemy HP");
        Check(assert, !flow.MoveCurrentMember(2.6f) && flow.MovementLeft == 2.5f && flow.ActionPoints == 1,
            "Over-limit movement rejection preserves movement and action points");
        Check(assert, !flow.UseSupplyCurrentMember() && flow.Supplies == 1 && flow.ActionPoints == 1,
            "Unneeded supply rejection preserves item and action point");

        CompleteEncounterByAttacks(flow);
        Check(assert, flow.CombatCompleted && !flow.CombatActive && flow.EnemyHP == 0,
            "Combat resolves through valid attacks");
        CompleteDungeonEnding(flow, ManalabMechanismPath.Repaired, assert);
    }

    private static void TestBrokenEscapeAndEnding(Action<bool, string> assert)
    {
        LocalDemoFlow flow = PrepareEncounter(false);
        Check(assert, !flow.UseSupplyCurrentMember() && flow.Supplies == 0 && flow.ActionPoints == 1,
            "Missing-supply rejection preserves the current action");
        Require(flow.MoveCurrentMember(0f, -.8f), flow, "Move beyond escape interaction range");
        Check(assert, flow.GetEnemyDistance(flow.ActiveMember) > LocalDemoMovement.OperateRangeMeters &&
            !flow.OperateEscapeRoute() && flow.ActionPoints == 1,
            "Escape route cannot be operated from outside the world-space interaction range");
        CompleteEncounterByEscape(flow);
        Check(assert, flow.CombatCompleted && !flow.CombatActive && flow.EnemyHP == 12 &&
            flow.EnemyTurns == 2 && flow.EscapeRouteOpened && flow.MonsterObserved,
            "Observing and opening the route resolves combat without a kill");
        CompleteDungeonEnding(flow, ManalabMechanismPath.Broken, assert);
    }

    private static void TestFiveRoundFallback(Action<bool, string> assert)
    {
        LocalDemoFlow flow = PrepareEncounter(false);
        int actions = 0;
        while (flow.CombatActive && actions < 18)
        {
            Require(flow.EndCurrentAction(), flow, "End action during fallback");
            actions++;
        }

        Check(assert, !flow.CombatActive && flow.CombatCompleted &&
            flow.EnemyTurns == 5 && flow.EnemyHP == 12,
            "Five-round fallback safely ends combat without a kill");
    }

    private static void TestSupplyBoundaries(Action<bool, string> assert)
    {
        LocalDemoFlow flow = PrepareEncounter(true);

        Require(flow.EndCurrentAction(), flow, "End first member action");
        Require(flow.EndCurrentAction(), flow, "End second member action");
        Require(flow.EndCurrentAction(), flow, "End first player round");
        Require(flow.MoveCurrentMember(1f), flow, "Second-round approach");
        Require(flow.EndCurrentAction(), flow, "End fourth member action");
        Require(flow.EndCurrentAction(), flow, "End fifth member action");
        Require(flow.EndCurrentAction(), flow, "End second player round");
        Check(assert, flow.PartyHP == 22,
            "Enemy pressure is reflected in bounded party health");

        Require(flow.UseSupplyCurrentMember(), flow, "Use healing supply");
        Check(assert, flow.PartyHP == 24 && flow.Supplies == 0 &&
            flow.ActiveMember == 1 && flow.ActionPoints == 1,
            "Supply use heals the party, consumes one item, and advances the turn");

        Require(flow.EndCurrentAction(), flow, "End second member after healing");
        Require(flow.EndCurrentAction(), flow, "End third member after healing");
        Require(flow.EndCurrentAction(), flow, "End third player round");
        int actionPointsBeforeFailure = flow.ActionPoints;
        Check(assert, !flow.UseSupplyCurrentMember() &&
            flow.Supplies == 0 && flow.ActionPoints == actionPointsBeforeFailure,
            "Rejected use after supplies run out consumes no action");
    }

    private static LocalDemoFlow PrepareEncounter(bool buySupply)
    {
        var flow = new LocalDemoFlow();
        Require(flow.SpeakGuild(), flow, "Speak with guild");
        Require(flow.AcceptResidentQuest(), flow, "Accept resident commission");
        if (buySupply) Require(flow.BuySupply(), flow, "Buy a supply");
        Require(flow.EnterResourceArea(), flow, "Enter resource field");
        Require(flow.ObserveField(), flow, "Observe the field");
        Require(flow.RecoverSample(), flow, "Recover a sample");
        Require(flow.RecoverFieldEvidence(), flow, "Recover field evidence");
        Require(flow.BeginEncounter(), flow, "Begin encounter");
        return flow;
    }

    private static void CompleteEncounterByAttacks(LocalDemoFlow flow)
    {
        int actions = 0;
        while (flow.CombatActive && actions < 24)
        {
            actions++;
            float distance = flow.EnemyDistances[flow.ActiveMember];
            if (distance > 2.2f)
            {
                float movement = Math.Min(flow.MovementLeft, distance - 2.2f);
                if (movement > 0f) Require(flow.MoveCurrentMember(movement), flow, "Approach enemy");
            }

            if (flow.EnemyDistances[flow.ActiveMember] <= 2.2001f)
                Require(flow.AttackCurrentMember(), flow, "Attack enemy");
            else
                Require(flow.EndCurrentAction(), flow, "End unavailable attack action");
        }

        if (flow.CombatActive)
            throw new InvalidOperationException("Combat did not finish within the test action limit.");
    }

    private static void CompleteEncounterByEscape(LocalDemoFlow flow)
    {
        Require(flow.MoveCurrentMember(1.6f), flow, "Approach escape route");
        Require(flow.OperateEscapeRoute(), flow, "Open escape route");
        Require(flow.EndCurrentAction(), flow, "End second member action");
        Require(flow.InspectCurrentMember(), flow, "Observe the monster");

        int actions = 0;
        while (flow.CombatActive && actions < 8)
        {
            Require(flow.EndCurrentAction(), flow, "End nonlethal action");
            actions++;
        }

        if (flow.CombatActive)
            throw new InvalidOperationException("Observed open escape route did not resolve combat.");
    }

    private static void CompleteDungeonEnding(
        LocalDemoFlow flow,
        ManalabMechanismPath path,
        Action<bool, string> assert)
    {
        Require(flow.EnterDungeon(), flow, "Enter dungeon");
        bool prematureMechanismRejected = path == ManalabMechanismPath.Repaired
            ? !flow.RepairMechanism()
            : !flow.BreakMechanism();
        Check(assert, prematureMechanismRejected,
            "Mechanism operation is gated by observation: " + path);
        Check(assert, !flow.RecoverDungeonEvidence() && !flow.DungeonEvidenceRecovered,
            "Cannot recover dungeon evidence before opening the mechanism");
        Check(assert, !flow.TriggerManaAnomaly(),
            "Cannot trigger the anomaly before recovering evidence");
        Check(assert, !flow.StartEnding() && flow.Region == ManalabRegion.Dungeon,
            "Cannot start the ending before the anomaly");

        Require(flow.ObserveDungeon(), flow, "Observe dungeon mechanism");
        if (path == ManalabMechanismPath.Repaired)
            Require(flow.RepairMechanism(), flow, "Repair mechanism");
        else
            Require(flow.BreakMechanism(), flow, "Break mechanism");

        Check(assert, flow.MechanismPath == path,
            "Selected mechanism path is recorded: " + path);
        bool alternatePathSucceeded = path == ManalabMechanismPath.Repaired
            ? flow.BreakMechanism()
            : flow.RepairMechanism();
        Check(assert, !alternatePathSucceeded && flow.MechanismPath == path,
            "Mechanism paths are exclusive: " + path);
        Require(flow.RecoverDungeonEvidence(), flow, "Recover dungeon evidence");
        Check(assert, !flow.RecoverDungeonEvidence() && flow.DungeonEvidenceRecovered,
            "Duplicate dungeon evidence recovery is rejected");
        Require(flow.TriggerManaAnomaly(), flow, "Trigger mana anomaly");
        Require(flow.StartEnding(), flow, "Start dragon ending");
        Check(assert, flow.EndingStarted && flow.Region == ManalabRegion.Ending,
            "Ending state is reached after evidence: " + path);
    }

    private static void Require(bool condition, LocalDemoFlow flow, string action)
    {
        if (!condition)
            throw new InvalidOperationException(action + " failed: " + flow.LastMessage);
    }

    private static void Check(Action<bool, string> assert, bool condition, string message)
    {
        assert(condition, message);
    }
}
