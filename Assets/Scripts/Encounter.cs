using System;
using System.Collections.Generic;

public class Encounter
{
    private const int MaxLogLines = 24;
    private readonly List<string> _logLines = new List<string>();
    private Random _rng;
    private int _turnNumber;

    public int HP { get; private set; }
    public int EnemyHP { get; private set; }
    public int Stamina { get; private set; }
    public int AP { get; private set; }
    public float MoveLeft { get; private set; }
    public float Density { get; private set; }
    public float Stored { get; private set; }
    public bool Combat { get; private set; }
    public bool Won { get; private set; }
    public bool Lost { get; private set; }
    public bool Sealed { get; private set; }
    public bool Broken { get; private set; }
    public string Log { get; private set; }
    public string Order { get; private set; }

    // Configurable 5 attributes
    public int Might { get; set; } = 2;
    public int Agility { get; set; } = 2;
    public int Focus { get; set; } = 2;
    public int Willpower { get; set; } = 2;
    public int Resonance { get; set; } = 2;

    // Configurable crystal properties
    public float CrystalCapacity { get; set; } = 20f;
    public float CrystalBoostMax { get; set; } = 4.0f;
    public float CrystalRange { get; set; } = 8.0f;
    public float CrystalExchangeRate { get; set; } = 0.25f;
    public float CrystalDisperseRate { get; set; } = 0.10f;

    // Configurable combat & range rules
    public float MeleeRange { get; set; } = 2.5f;
    public float CastRange { get; set; } = 12.0f;
    public float EnemyAttackRange { get; set; } = 4.0f;
    public int BaseMaxHP { get; set; } = 30;
    public int BaseMaxStamina { get; set; } = 20;
    public int BaseMaxAP { get; set; } = 3;
    public int EnemyMaxHP { get; set; } = 30;
    public int EnemyAgility { get; set; } = 2;
    public int EnemyAttackBonus { get; set; } = 2;

    public int Seed
    {
        get { return _seed; }
        set
        {
            _seed = value;
            _rng = new Random(_seed);
        }
    }
    private int _seed = 12345;

    public Encounter()
    {
        _rng = new Random(_seed);
        HP = BaseMaxHP;
        EnemyHP = EnemyMaxHP;
        Stamina = BaseMaxStamina;
        AP = 0;
        MoveLeft = 0f;
        Density = 0f;
        Stored = 12f;
        Combat = false;
        Won = false;
        Lost = false;
        Sealed = false;
        Broken = false;
        Order = string.Empty;
        Log = string.Empty;
        AddLog("Encounter initialized.");
    }

    public void SetSeed(int seed)
    {
        Seed = seed;
    }

    public void Tick(float seconds, float baseDensity, float crystalDistance)
    {
        if (seconds <= 0f)
        {
            return;
        }

        float ambient = Math.Max(0f, baseDensity);
        float dist = Math.Max(0f, crystalDistance);
        float proximity = CrystalRange > 0f ? Math.Max(0f, 1f - dist / CrystalRange) : 0f;
        float resScale = 1f + Math.Max(0, Resonance) * 0.1f;

        float targetDensity = ambient;

        if (!Sealed && !Broken && Stored > 0f)
        {
            float capacity = Math.Max(1f, CrystalCapacity);
            float crystalPotential = (Stored / capacity) * 10f;
            float gradient = crystalPotential - ambient;

            if (gradient >= 0f)
            {
                float release = Math.Min(Stored, (gradient * CrystalExchangeRate + CrystalDisperseRate) * proximity * resScale * seconds);
                Stored -= release;
            }
            else
            {
                float absorb = Math.Min(capacity - Stored, (-gradient) * CrystalExchangeRate * proximity * resScale * seconds);
                Stored += absorb;
            }

            float storedRatio = Math.Min(1f, Stored / Math.Max(1f, capacity * 0.4f));
            float boost = CrystalBoostMax * proximity * storedRatio * (1f + Math.Max(0, Resonance - 2) * 0.05f);
            targetDensity = ambient + boost;
        }
        else if (Broken && Stored > 0f)
        {
            float disperse = Math.Min(Stored, CrystalDisperseRate * 5f * seconds);
            Stored -= disperse;
            targetDensity = ambient + disperse * proximity;
        }

        float blend = Math.Min(1f, seconds * 2.0f);
        Density = Math.Max(0f, Density + (targetDensity - Density) * blend);
    }

    public void Toggle()
    {
        if (Broken)
        {
            AddLog("Cannot toggle seal: crystal is broken.");
            return;
        }

        Sealed = !Sealed;
        AddLog(Sealed ? "Crystal sealed." : "Crystal unsealed.");
    }

    public void Break()
    {
        if (Broken)
        {
            AddLog("Crystal is already broken.");
            return;
        }

        Broken = true;
        Sealed = false;
        float burst = Stored * 0.5f;
        Stored -= burst;
        Density = Math.Max(0f, Density + burst);
        AddLog("Crystal shattered! Released " + burst.ToString("0.0") + " mana into local density.");
    }

    public void Begin()
    {
        if (Combat)
        {
            AddLog("Cannot begin: combat is already active.");
            return;
        }

        if (HP <= 0 || Won || Lost)
        {
            HP = BaseMaxHP;
            Stamina = BaseMaxStamina;
        }

        EnemyHP = EnemyMaxHP;
        Won = false;
        Lost = false;
        Combat = true;
        _turnNumber = 1;

        int playerRoll = RollDice(1, 20) + Agility;
        int enemyRoll = RollDice(1, 20) + EnemyAgility;
        bool playerFirst = playerRoll >= enemyRoll;

        Order = playerFirst
            ? "Player (" + playerRoll + ") -> Enemy (" + enemyRoll + ")"
            : "Enemy (" + enemyRoll + ") -> Player (" + playerRoll + ")";

        RefreshTurnResources();
        AddLog("Combat started at 7m! Initiative: " + Order + ".");
    }

    public void EndTurn(float distance)
    {
        if (!Combat || Won || Lost)
        {
            AddLog("Cannot end turn: no active combat.");
            return;
        }

        float dist = Math.Max(0f, distance);
        if (dist <= EnemyAttackRange)
        {
            int enemyDmg = Math.Max(1, RollDice(1, 6) + EnemyAttackBonus);
            HP = Math.Max(0, HP - enemyDmg);
            AddLog("Enemy attacks at " + dist.ToString("0.0") + "m for " + enemyDmg + " damage! HP: " + HP + ".");
            if (HP <= 0)
            {
                Lost = true;
                Combat = false;
                AP = 0;
                MoveLeft = 0f;
                AddLog("You have fallen. Combat lost.");
                return;
            }
        }
        else
        {
            AddLog("Enemy is at " + dist.ToString("0.0") + "m (> " + EnemyAttackRange.ToString("0.0") + "m) and cannot reach.");
        }

        _turnNumber++;
        int regen = 2 + Math.Max(0, Willpower / 2);
        Stamina = Math.Min(BaseMaxStamina, Stamina + regen);
        RefreshTurnResources();
        AddLog("Turn " + _turnNumber + " begins. AP: " + AP + ", Move: " + MoveLeft.ToString("0.0") + "m, Stamina: " + Stamina + ".");
    }

    public void SpendMove(float meters)
    {
        if (!Combat || Won || Lost)
        {
            AddLog("Cannot move: no active combat.");
            return;
        }

        if (meters <= 0f)
        {
            AddLog("Cannot move: distance must be positive.");
            return;
        }

        if (meters > MoveLeft + 0.0001f)
        {
            AddLog("Cannot move " + meters.ToString("0.0") + "m: only " + MoveLeft.ToString("0.0") + "m left.");
            return;
        }

        MoveLeft = Math.Max(0f, MoveLeft - meters);
        AddLog("Moved " + meters.ToString("0.0") + "m. MoveLeft: " + MoveLeft.ToString("0.0") + "m.");
    }

    public void Attack(float distance)
    {
        if (!Combat || Won || Lost)
        {
            AddLog("Cannot attack: no active combat.");
            return;
        }

        if (AP < 1)
        {
            AddLog("Cannot attack: insufficient AP.");
            return;
        }

        const int attackStaminaCost = 2;
        if (Stamina < attackStaminaCost)
        {
            AddLog("Cannot attack: need " + attackStaminaCost + " stamina, have " + Stamina + ".");
            return;
        }

        if (distance > MeleeRange)
        {
            AddLog("Cannot attack: target at " + distance.ToString("0.0") + "m is beyond melee range (" + MeleeRange.ToString("0.0") + "m).");
            return;
        }

        AP -= 1;
        Stamina -= attackStaminaCost;
        int dmg = Math.Max(1, RollDice(1, 6) + Might);
        EnemyHP = Math.Max(0, EnemyHP - dmg);
        AddLog("Attacked for " + dmg + " damage! EnemyHP: " + EnemyHP + ".");

        if (EnemyHP <= 0)
        {
            Won = true;
            Combat = false;
            AddLog("Enemy defeated! Combat won.");
        }
    }

    public float Cast(int principle, int power, float distance)
    {
        string reason = ValidateCast(principle, power, distance, checkCombatAndRange: true);
        if (reason != null)
        {
            AddLog("Cast failed: " + reason);
            return 0f;
        }

        int stamCost = GetStaminaCost(power);
        int apCost = Combat ? 1 : 0;

        AP -= apCost;
        Stamina -= stamCost;

        if (principle == 0)
        {
            int dmg = power * 4 + Focus + RollDice(1, 4);
            EnemyHP = Math.Max(0, EnemyHP - dmg);
            AddLog("Cast Thermal (P" + power + ") for " + dmg + " damage! EnemyHP: " + EnemyHP + ".");
            if (EnemyHP <= 0)
            {
                Won = true;
                Combat = false;
                AddLog("Enemy defeated! Combat won.");
            }
            return 0f;
        }

        if (principle == 1)
        {
            float push = power * 2.0f + Willpower * 0.5f;
            AddLog("Cast Wind Push (P" + power + ") pushing target " + push.ToString("0.0") + "m.");
            return push;
        }

        int heal = power * 4 + Focus;
        int prevHp = HP;
        HP = Math.Min(BaseMaxHP, HP + heal);
        int actualHeal = HP - prevHp;
        AddLog("Cast Self Heal (P" + power + ") for +" + actualHeal + " HP. HP: " + HP + "/" + BaseMaxHP + ".");
        return 0f;
    }

    public string Preview(int principle, int power)
    {
        if (principle < 0 || principle > 2 || power < 1 || power > 3)
        {
            return "Invalid spell (principle 0..2, power 1..3).";
        }

        string name = GetPrincipleName(principle);
        float reqDensity = GetRequiredDensity(power);
        int stamCost = GetStaminaCost(power);
        int apCost = Combat ? 1 : 0;

        string effect;
        if (principle == 0)
        {
            int minDmg = power * 4 + Focus + 1;
            int maxDmg = power * 4 + Focus + 4;
            effect = minDmg + "-" + maxDmg + " dmg";
        }
        else if (principle == 1)
        {
            float push = power * 2.0f + Willpower * 0.5f;
            effect = push.ToString("0.0") + "m push";
        }
        else
        {
            int heal = power * 4 + Focus;
            effect = "+" + heal + " HP";
        }

        string reason = ValidateCast(principle, power, 0f, checkCombatAndRange: false);
        string status = reason == null ? "Ready" : "Blocked: " + reason;

        return name + " P" + power + " [" + effect + "] | Need Density " + reqDensity.ToString("0.0")
            + ", Stamina " + stamCost + ", AP " + apCost + " | " + status;
    }

    private string ValidateCast(int principle, int power, float distance, bool checkCombatAndRange)
    {
        if (principle < 0 || principle > 2)
        {
            return "Invalid principle " + principle + " (expected 0..2).";
        }

        if (power < 1 || power > 3)
        {
            return "Invalid power " + power + " (expected 1..3).";
        }

        if (Lost || HP <= 0)
        {
            return "Cannot cast while defeated.";
        }

        if (principle != 2 && !Combat)
        {
            return GetPrincipleName(principle) + " can only be cast in combat.";
        }

        if (Combat && (Won || Lost))
        {
            return "Combat is already over.";
        }

        if (Combat && AP < 1)
        {
            return "Insufficient AP (need 1).";
        }

        int stamCost = GetStaminaCost(power);
        if (Stamina < stamCost)
        {
            return "Insufficient Stamina (need " + stamCost + ", have " + Stamina + ").";
        }

        float reqDensity = GetRequiredDensity(power);
        if (Density + 0.0001f < reqDensity)
        {
            return "Insufficient Density (need " + reqDensity.ToString("0.0") + ", have " + Density.ToString("0.0") + ").";
        }

        if (checkCombatAndRange && principle != 2 && distance > CastRange)
        {
            return "Target out of range (" + distance.ToString("0.0") + "m > " + CastRange.ToString("0.0") + "m).";
        }

        return null;
    }

    private void RefreshTurnResources()
    {
        AP = BaseMaxAP;
        MoveLeft = 5.0f + Agility * 0.5f;
    }

    private int RollDice(int count, int sides)
    {
        int total = 0;
        for (int i = 0; i < count; i++)
        {
            total += _rng.Next(1, sides + 1);
        }
        return total;
    }

    private static float GetRequiredDensity(int power)
    {
        if (power == 1) return 2.0f;
        if (power == 2) return 5.0f;
        return 8.0f;
    }

    private static int GetStaminaCost(int power)
    {
        return 1 + power * 2;
    }

    private static string GetPrincipleName(int principle)
    {
        if (principle == 0) return "Thermal";
        if (principle == 1) return "Wind Push";
        return "Self Heal";
    }

    private void AddLog(string message)
    {
        _logLines.Add(message);
        if (_logLines.Count > MaxLogLines)
        {
            _logLines.RemoveAt(0);
        }
        Log = string.Join("\n", _logLines);
    }
}
