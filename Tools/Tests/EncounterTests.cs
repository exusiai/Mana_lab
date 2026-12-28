using System;

public static class EncounterTests
{
    private static int _passed;
    private static int _failed;

    public static int Main()
    {
        TestInitialContract();
        TestDensityThresholdsAndCrystalBoost();
        TestSealAndBreak();
        TestChannelAndRelease();
        TestOutsideCombatHealOnly();
        TestCombatInitiativeMoveAttackAndNoAutoEndTurn();
        TestCastThermalWindPushAndValidation();
        TestEnemyAutoAttackWithin4mAndLoss();
        TestWinCondition();
        TestDeterminismWithSeed();

        Console.WriteLine("Passed: " + _passed + ", Failed: " + _failed);
        return _failed == 0 ? 0 : 1;
    }

    private static void Assert(bool condition, string message)
    {
        if (condition)
        {
            _passed++;
        }
        else
        {
            _failed++;
            Console.WriteLine("FAIL: " + message);
        }
    }

    private static void TestInitialContract()
    {
        var e = new Encounter();
        Assert(e.HP == 30, "Starting HP should be 30");
        Assert(e.Stamina == 20, "Starting Stamina should be 20");
        Assert(!e.Combat && !e.Won && !e.Lost, "Combat/Won/Lost should start false");
        Assert(!e.Sealed && !e.Broken, "Sealed/Broken should start false");
        Assert(e.Stored > 0f, "Crystal should start with stored mana");
        Assert(e.Log != null && e.Log.Length > 0, "Log should be initialized");
        Assert(e.Order != null, "Order should be non-null");
    }

    private static void TestDensityThresholdsAndCrystalBoost()
    {
        var e = new Encounter();
        // Far from crystal at baseDensity = 2 -> Density ~ 2 (unlocks P1, blocks P2)
        e.Tick(2.0f, 2.0f, 20.0f, crystalAmbient: 5);
        Assert(e.Density >= 1.99f && e.Density < 2.5f, "Far from crystal, density should be ~2");
        Assert(e.Preview(2, 1).Contains("Ready"), "P1 should be ready at density 2");
        Assert(e.Preview(2, 2).Contains("Blocked"), "P2 should be blocked at density 2");

        // Close to crystal at baseDensity = 2 -> crystal boost unlocks P2 (>= 5)
        e.Tick(2.0f, 2.0f, 0.5f, crystalAmbient: 5);
        Assert(e.Density >= 5.0f, "Close to crystal at base 2 should boost density >= 5, got " + e.Density);
        Assert(e.Preview(2, 2).Contains("Ready"), "P2 should be ready with crystal boost");

        // Close to crystal at baseDensity = 5 -> crystal boost unlocks P3 (>= 8)
        e.Tick(2.0f, 5.0f, 0.5f);
        Assert(e.Density >= 8.0f, "Close to crystal at base 5 should boost density >= 8, got " + e.Density);
        Assert(e.Preview(2, 3).Contains("Ready"), "P3 should be ready with crystal boost");
    }

    private static void TestChannelAndRelease()
    {
        var e = new Encounter();
        e.Tick(1, 5, 0);
        e.Break();
        float peak = e.Density;
        e.Tick(3, 5, 0);
        Assert(e.Density < peak && e.Density > 5 && e.Stored == 0, "Released field should decay locally");
        e.Tick(1, 5, 20);
        Assert(e.Density == 5, "Burst must stay at the crystal");
        e.Throughput = 4;
        Assert(e.Preview(2,2).Contains("Throughput"), "Throughput should cap channeling");
        e.Efficiency = 2;
        Assert(e.Preview(2,2).Contains("Ready"), "Efficiency should reduce channel load");
        e.Control = 3;
        Assert(e.Preview(2,2).Contains("control"), "Complex formulas need control");
    }

    private static void TestSealAndBreak()
    {
        var e = new Encounter();
        e.Toggle();
        Assert(e.Sealed, "Toggle should seal crystal");
        e.Tick(2.0f, 2.0f, 0.5f);
        Assert(e.Density < 2.5f, "Sealed crystal should not boost local density");

        e.Toggle();
        Assert(!e.Sealed, "Toggle again should unseal crystal");

        float storedBefore = e.Stored;
        e.Break();
        Assert(e.Broken && !e.Sealed, "Break should set Broken=true and Sealed=false");
        Assert(e.Stored < storedBefore && e.Density > 2.0f, "Break should release burst into local density");

        e.Toggle();
        Assert(!e.Sealed && e.Log.Contains("broken"), "Toggle when broken should fail with reason");
    }

    private static void TestOutsideCombatHealOnly()
    {
        var e = new Encounter();
        e.Tick(2.0f, 5.0f, 1.0f);

        float push = e.Cast(1, 1, 7.0f);
        Assert(push == 0f && e.Log.Contains("only be cast in combat"), "Wind push outside combat should fail");

        e.Cast(0, 1, 7.0f);
        Assert(e.Log.Contains("only be cast in combat"), "Thermal outside combat should fail");

        int stamBefore = e.Stamina;
        e.Cast(2, 1, 0f);
        Assert(e.Stamina < stamBefore, "Self heal outside combat should succeed and spend stamina");
    }

    private static void TestCombatInitiativeMoveAttackAndNoAutoEndTurn()
    {
        var e = new Encounter();
        e.Begin();
        Assert(e.Combat, "Begin should start combat");
        Assert(e.Order.Contains("Player") && e.Order.Contains("Enemy"), "Order should contain initiative");
        Assert(e.AP == 3, "Player should start turn with 3 AP");
        Assert(e.MoveLeft > 0f, "Player should start turn with movement");

        float moveBefore = e.MoveLeft;
        e.SpendMove(2.0f);
        Assert(Math.Abs(e.MoveLeft - (moveBefore - 2.0f)) < 0.001f, "SpendMove should reduce MoveLeft");

        e.SpendMove(100.0f);
        Assert(e.Log.Contains("only"), "Overspending MoveLeft should fail with reason");

        // Attack out of melee range (7m)
        int apBefore = e.AP;
        e.Attack(7.0f);
        Assert(e.AP == apBefore && e.Log.Contains("melee range"), "Attack at 7m should fail");

        // Spend all AP in melee -> must NOT auto-end turn
        int enemyHpBefore = e.EnemyHP;
        e.Attack(1.5f);
        e.Attack(1.5f);
        e.Attack(1.5f);
        Assert(e.AP == 0, "All AP spent");
        Assert(e.EnemyHP < enemyHpBefore, "Enemy took damage");
        Assert(e.Combat, "Combat should NOT auto-end when AP reaches 0");
    }

    private static void TestCastThermalWindPushAndValidation()
    {
        var e = new Encounter();
        e.Tick(2.0f, 5.0f, 0.5f); // Density >= 8
        e.Begin();

        float push = e.Cast(1, 2, 7.0f);
        Assert(push > 0f, "Wind push should return positive push meters, got " + push);

        int enemyHpBefore = e.EnemyHP;
        float thermalRet = e.Cast(0, 2, 7.0f);
        Assert(thermalRet == 0f && e.EnemyHP < enemyHpBefore, "Thermal should deal damage and return 0");

        float invalidRet = e.Cast(5, 1, 7.0f);
        Assert(invalidRet == 0f && e.Log.Contains("Invalid principle"), "Invalid principle should fail");
    }

    private static void TestEnemyAutoAttackWithin4mAndLoss()
    {
        var e = new Encounter();
        e.Begin();

        // End turn at 7m -> enemy cannot reach (>4m)
        e.EndTurn(7.0f);
        Assert(e.HP == 30, "Enemy at 7m should not attack");
        Assert(e.AP == 3, "AP should refresh on new turn");

        // End turn at 4m -> enemy attacks automatically
        e.EndTurn(4.0f);
        Assert(e.HP < 30, "Enemy at 4m should attack automatically");

        // Fight until Lost
        int safety = 0;
        while (e.Combat && safety < 30)
        {
            e.EndTurn(2.0f);
            safety++;
        }
        Assert(e.Lost && !e.Combat && e.HP == 0, "Player should lose when HP reaches 0");
    }

    private static void TestWinCondition()
    {
        var e = new Encounter();
        e.Focus = 10;
        e.Tick(2.0f, 8.0f, 1.0f);
        e.Begin();
        e.Cast(0, 3, 7.0f);
        e.Cast(0, 3, 7.0f);
        Assert(e.Won && !e.Combat && e.EnemyHP == 0, "Defeating enemy should set Won=true, Combat=false");
    }

    private static void TestDeterminismWithSeed()
    {
        var a = new Encounter();
        a.SetSeed(999);
        a.Begin();
        a.Attack(1.5f);

        var b = new Encounter();
        b.SetSeed(999);
        b.Begin();
        b.Attack(1.5f);

        Assert(a.Order == b.Order && a.EnemyHP == b.EnemyHP, "Same seed should produce identical initiative and damage");
    }
}
