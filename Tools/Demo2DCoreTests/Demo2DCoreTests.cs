using System;
using Manalab.Core;

static class Demo2DCoreTests
{
    static void Assert(bool condition, string message)
    {
        if (!condition) throw new Exception("ASSERTION FAILED: " + message);
    }

    static int Main()
    {
        // 1. WorldState tests
        var ws = new WorldState();
        Assert(ws.Version == 0, "Initial version should be 0");
        Assert(!ws.GetFlag("quest_accepted"), "Unset flag defaults to false");
        Assert(ws.SetFlag("quest_accepted", true), "Setting flag to new value returns true");
        Assert(!ws.SetFlag("quest_accepted", true), "Setting flag to same value is idempotent");
        Assert(ws.Version == 1, "Version increments once for distinct change");

        Assert(ws.AddCounter("clues", 2) == 2, "AddCounter returns updated total");
        var snap = ws.CreateSnapshot();
        var wsCopy = new WorldState();
        wsCopy.ApplySnapshot(snap);
        Assert(wsCopy.GetFlag("quest_accepted") && wsCopy.GetCounter("clues") == 2 && wsCopy.Version == snap.Version,
            "Snapshot round-trip preserves state and version");

        // 2. CharacterState tests (independent Physical vs Mental stamina)
        var hero = new CharacterState("p1", "旅人A", maxHP: 30, maxPhysicalStamina: 15, maxMentalStamina: 20);
        Assert(hero.SpendMentalStamina(8), "Can spend mental stamina");
        Assert(hero.MentalStamina == 12 && hero.PhysicalStamina == 15,
            "Mental and physical stamina are independent");
        Assert(!hero.SpendPhysicalStamina(20), "Cannot overspend physical stamina");
        Assert(hero.ApplyDamage(12) == 12 && hero.HP == 18, "Damage reduces HP accurately");
        Assert(hero.Heal(50) == 12 && hero.HP == 30, "Heal clamps to MaxHP");

        // 3. CrystalState tests (Sealed/Open/Exchange/Break)
        var crystal = new CrystalState("c1", purity: 0.8f, volume: 25f, hardness: 2f, initialFillRatio: 0.8f, isSealed: true);
        Assert(Math.Abs(crystal.Capacity - 20f) < 0.001f, "Capacity equals Volume * Purity");
        Assert(Math.Abs(crystal.TickExchange(1f, ambientDensity: 2f)) < 0.0001f, "Sealed crystal does not exchange Mana");
        Assert(crystal.ToggleSeal() && !crystal.IsSealed, "ToggleSeal opens crystal");
        float flowedOut = crystal.TickExchange(1f, ambientDensity: 2f);
        Assert(flowedOut > 0f && crystal.StoredMana < 16f, "Open high-concentration crystal releases Mana");
        float beforeBreak = crystal.StoredMana;
        float burst = crystal.BreakBurst();
        Assert(crystal.IsBroken && crystal.StoredMana == 0f && Math.Abs(burst - beforeBreak) < 0.001f,
            "BreakBurst releases all remaining Mana once");
        Assert(crystal.BreakBurst() == 0f && !crystal.ToggleSeal(), "Broken crystal cannot burst or reseal again");

        Console.WriteLine("PASS: Demo2DCoreTests (WorldState, CharacterState, CrystalState)");
        return 0;
    }
}
