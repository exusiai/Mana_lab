using System;

public static class LocalDemoMovementTests
{
    public static void Run(Action<bool, string> assert)
    {
        TestContinuousMovementAndActorIsolation(assert);
        TestBudgetAndWorldBounds(assert);
        TestAttackRangeAgainstWorldDistance(assert);
        TestEndingTimeline(assert);
    }

    private static void TestContinuousMovementAndActorIsolation(Action<bool, string> assert)
    {
        LocalDemoFlow flow = PrepareEncounter();
        float member0X = flow.GetMemberX(0);
        float member0Y = flow.GetMemberY(0);
        float member1X = flow.GetMemberX(1);
        float member1Y = flow.GetMemberY(1);

        float moved = flow.AdvanceCombatMovement(.5f, 1f, 0f);
        Check(assert, Nearly(moved, 1.5f) &&
            Nearly(flow.GetMemberX(0), member0X + 1.5f) &&
            Nearly(flow.GetMemberY(0), member0Y) &&
            Nearly(flow.MovementLeft, 1f) &&
            Nearly(flow.Movement.LastMovedDistanceMeters, 1.5f),
            "Frame movement advances the current actor by speed × time and spends actual meters");
        Check(assert, Nearly(flow.GetMemberX(1), member1X) && Nearly(flow.GetMemberY(1), member1Y),
            "Continuous movement leaves non-active party members stationary");

        Require(flow.EndCurrentAction(), flow, "Advance from member zero to member one");
        moved = flow.AdvanceCombatMovement(.5f, 0f, 1f);
        Check(assert, flow.ActiveMember == 1 && Nearly(moved, 1.5f) &&
            Nearly(flow.GetMemberX(1), member1X) &&
            Nearly(flow.GetMemberY(1), member1Y + 1.5f) &&
            Nearly(flow.GetMemberX(0), member0X + 1.5f),
            "Continuous movement follows the active actor after turn advancement");

        LocalDemoMovement targetMovement = new LocalDemoMovement();
        float targetY = targetMovement.GetY(0) + 1.5f;
        Check(assert, targetMovement.SetTarget(targetMovement.GetX(0), targetY) &&
            Nearly(targetMovement.Advance(.5f, 0f, 0f), 1.5f) &&
            Nearly(targetMovement.GetY(0), targetY),
            "Click-to-move advances continuously toward its world-space target");
        Check(assert, !targetMovement.SetTarget(LocalDemoMovement.MaxX + .1f, 0f),
            "Click-to-move rejects a target outside the play area");
    }

    private static void TestBudgetAndWorldBounds(Action<bool, string> assert)
    {
        var movement = new LocalDemoMovement();
        float startX = movement.GetX(0);
        float startY = movement.GetY(0);
        Check(assert, !movement.MoveBy(2.6f, 0f) &&
            Nearly(movement.MovementLeftMeters, LocalDemoMovement.MovementBudgetPerTurnMeters) &&
            Nearly(movement.GetX(0), startX),
            "Over-budget movement is rejected without moving or spending budget");

        movement.BeginTurn(1);
        float member0X = movement.GetX(0);
        float member1X = movement.GetX(1);
        float member1Y = movement.GetY(1);
        Check(assert, movement.MoveBy(0f, 1.25f) &&
            Nearly(movement.GetX(0), member0X) &&
            Nearly(movement.GetX(1), member1X) &&
            Nearly(movement.GetY(1), member1Y + 1.25f) &&
            Nearly(movement.MovementLeftMeters, 1.25f),
            "Discrete move applies only to the active actor and debits actual distance");

        movement = new LocalDemoMovement();
        for (int turn = 0; turn < 3; turn++)
        {
            if (turn > 0) movement.BeginTurn(0);
            movement.Advance(1f, 1f, 0f);
        }

        Check(assert, Nearly(movement.GetX(0), LocalDemoMovement.MaxX) &&
            movement.LastMoveBlockedByBoundary &&
            movement.MovementLeftMeters > 1f,
            "World boundary clamps continuous movement without charging blocked distance");
        Check(assert, movement.GetY(0) >= LocalDemoMovement.MinY &&
            movement.GetY(0) <= LocalDemoMovement.MaxY,
            "Movement remains inside the two-dimensional world bounds");
    }

    private static void TestAttackRangeAgainstWorldDistance(Action<bool, string> assert)
    {
        LocalDemoFlow flow = PrepareEncounter();
        float startDistance = flow.GetEnemyDistance(0);
        Check(assert, startDistance > LocalDemoMovement.AttackRangeMeters &&
            !flow.AttackCurrentMember() && flow.ActionPoints == 1,
            "An attack beyond 2.2 world meters is rejected without spending the action");

        Require(flow.MoveCurrentMember(startDistance - LocalDemoMovement.AttackRangeMeters - .15f),
            flow, "Move to just outside attack range");
        Check(assert, flow.GetEnemyDistance(0) > LocalDemoMovement.AttackRangeMeters &&
            !flow.AttackCurrentMember() && flow.ActionPoints == 1,
            "Attack remains rejected just beyond the world-space range");

        Require(flow.MoveCurrentMember(.2f), flow, "Move just inside attack range");
        Check(assert, flow.GetEnemyDistance(0) <= LocalDemoMovement.AttackRangeMeters &&
            flow.AttackCurrentMember() && flow.EnemyHP == 9,
            "Attack succeeds once actual two-dimensional distance is within range");
    }

    private static void TestEndingTimeline(Action<bool, string> assert)
    {
        var ending = new LocalDemoEndingSequence();
        ending.Start();
        ending.Advance(LocalDemoEndingSequence.DragonHoldSeconds);
        Check(assert, ending.DragonVisible && !ending.BlackScreen && !ending.TitleVisible,
            "Dragon hold completes before the fade transition");

        ending.Advance(LocalDemoEndingSequence.FadeToBlackSeconds);
        Check(assert, !ending.DragonVisible && ending.BlackScreen &&
            Nearly(ending.FadeToBlackAlpha, 1f) && !ending.TitleVisible,
            "Dragon fades to black before the title appears");

        ending.Advance(LocalDemoEndingSequence.LogoFadeSeconds / 2f);
        Check(assert, ending.TitleVisible && Nearly(ending.LogoAlpha, .5f),
            "Ending title fades in over its configured duration");
        ending.Advance(LocalDemoEndingSequence.LogoFadeSeconds / 2f);
        Check(assert, Nearly(ending.ElapsedSeconds,
            LocalDemoEndingSequence.DragonHoldSeconds +
            LocalDemoEndingSequence.FadeToBlackSeconds +
            LocalDemoEndingSequence.LogoFadeSeconds) &&
            Nearly(ending.LogoAlpha, 1f),
            "Ending reaches its stable title state after the full timeline");
    }

    private static LocalDemoFlow PrepareEncounter()
    {
        var flow = new LocalDemoFlow();
        Require(flow.AcceptResidentQuest(), flow, "Accept resident commission");
        Require(flow.EnterResourceArea(), flow, "Enter resource field");
        Require(flow.ObserveField(), flow, "Observe the field");
        Require(flow.RecoverSample(), flow, "Recover a sample");
        Require(flow.RecoverFieldEvidence(), flow, "Recover field evidence");
        Require(flow.BeginEncounter(), flow, "Begin encounter");
        return flow;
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

    private static bool Nearly(float left, float right)
    {
        return Math.Abs(left - right) < .001f;
    }
}
