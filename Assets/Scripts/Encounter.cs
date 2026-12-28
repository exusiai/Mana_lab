using System;
using System.Collections.Generic;

public class Encounter
{
    private const int MaxLogLines = 4;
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

    public float Throughput = 9, Perception = 1, Efficiency = 1;
    public int Control = 5;
    public bool EnemyFirst { get; private set; }
    public int Might { get; set; } = 2;
    public int Agility { get; set; } = 2;
    public int Focus { get; set; } = 2;
    public int Willpower { get; set; } = 2;

    // Configurable crystal properties
    public float Purity = .8f, Volume = 25, Hardness = 2;
    public float CrystalCapacity => Volume * Purity;
    float cloud;
    float proximity;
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
        Stored = CrystalCapacity * .8f;
        Combat = false;
        Won = false;
        Lost = false;
        Sealed = false;
        Broken = false;
        Order = string.Empty;
        Log = string.Empty;
        AddLog("遭遇战已初始化。");
    }

    public void SetSeed(int seed)
    {
        Seed = seed;
    }

    public void Tick(float seconds, float baseDensity, float crystalDistance, float? crystalAmbient = null)
    {
        if (seconds <= 0f)
        {
            return;
        }

        float ambient = Math.Max(0f, baseDensity);
        float dist = Math.Max(0f, crystalDistance);
        proximity = CrystalRange > 0f ? Math.Max(0f, 1f - dist / CrystalRange) : 0f;
        cloud *= (float)Math.Exp(-CrystalDisperseRate * seconds);
        if (!Sealed && !Broken)
        {
            float capacity = Math.Max(1f, CrystalCapacity);
            float crystalPotential = (Stored / capacity) * 10f;
            float gradient = crystalPotential - (crystalAmbient ?? ambient);
            float exchange = gradient * Math.Min(capacity/10f, CrystalExchangeRate * seconds);
            Stored = Math.Max(0, Math.Min(capacity, Stored - exchange));
            cloud = Math.Min(CrystalBoostMax, Math.Max(0, gradient) * CrystalBoostMax);
        }
        Density = ambient + cloud * proximity;
    }

    public void Toggle()
    {
        if (Broken)
        {
            AddLog("无法切换封印：魔晶已破碎。");
            return;
        }

        Sealed = !Sealed;
        if (Sealed) cloud = 0;
        AddLog(Sealed ? "魔晶已封印。" : "魔晶已解封。");
    }

    public void Break()
    {
        if (Broken)
        {
            AddLog("魔晶已经破碎。");
            return;
        }

        Broken = true;
        Sealed = false;
        float burst = Stored;
        Stored = 0;
        cloud += burst;
        Density += burst * proximity;
        AddLog("魔晶碎裂！向周围释放了 " + burst.ToString("0.0") + " 点魔力。");
    }

    public void Begin()
    {
        if (Combat)
        {
            AddLog("无法开始：战斗已在进行中。");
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
        EnemyFirst = !playerFirst;

        Order = playerFirst
            ? "玩家 (" + playerRoll + ") -> 敌人 (" + enemyRoll + ")"
            : "敌人 (" + enemyRoll + ") -> 玩家 (" + playerRoll + ")";

        RefreshTurnResources();
        AddLog("先攻顺序：" + Order + "。");
    }

    public void EndTurn(float distance)
    {
        if (!Combat || Won || Lost)
        {
            AddLog("无法结束回合：当前未处于战斗中。");
            return;
        }

        float dist = Math.Max(0f, distance);
        if (dist <= EnemyAttackRange)
        {
            int enemyDmg = Math.Max(1, RollDice(1, 6) + EnemyAttackBonus);
            HP = Math.Max(0, HP - enemyDmg);
            AddLog("敌人在 " + dist.ToString("0.0") + " 米处发动攻击，造成 " + enemyDmg + " 点伤害！生命：" + HP + "。");
            if (HP <= 0)
            {
                Lost = true;
                Combat = false;
                AP = 0;
                MoveLeft = 0f;
                AddLog("你已倒下，战斗失败。");
                return;
            }
        }
        else
        {
            AddLog("敌人距离 " + dist.ToString("0.0") + " 米（超过 " + EnemyAttackRange.ToString("0.0") + " 米），无法攻击。");
        }

        _turnNumber++;
        int regen = 2 + Math.Max(0, Willpower / 2);
        Stamina = Math.Min(BaseMaxStamina, Stamina + regen);
        RefreshTurnResources();
        AddLog("第 " + _turnNumber + " 回合开始。行动点：" + AP + "，移动：" + MoveLeft.ToString("0.0") + " 米，精力：" + Stamina + "。");
    }

    public void SpendMove(float meters)
    {
        if (!Combat || Won || Lost)
        {
            AddLog("无法移动：当前未处于战斗中。");
            return;
        }

        if (meters <= 0f)
        {
            AddLog("无法移动：距离必须大于 0。");
            return;
        }

        if (meters > MoveLeft + 0.0001f)
        {
            AddLog("无法移动 " + meters.ToString("0.0") + " 米：仅剩 " + MoveLeft.ToString("0.0") + " 米移动力。");
            return;
        }

        MoveLeft = Math.Max(0f, MoveLeft - meters);
    }

    public void Attack(float distance)
    {
        if (!Combat || Won || Lost)
        {
            AddLog("无法攻击：当前未处于战斗中。");
            return;
        }

        if (AP < 1)
        {
            AddLog("无法攻击：行动点不足。");
            return;
        }

        const int attackStaminaCost = 2;
        if (Stamina < attackStaminaCost)
        {
            AddLog("无法攻击：需要 " + attackStaminaCost + " 点精力，当前仅有 " + Stamina + " 点。");
            return;
        }

        if (distance > MeleeRange)
        {
            AddLog("无法攻击：目标距离 " + distance.ToString("0.0") + " 米，超出近战范围（" + MeleeRange.ToString("0.0") + " 米）。");
            return;
        }

        AP -= 1;
        Stamina -= attackStaminaCost;
        int dmg = Math.Max(1, RollDice(1, 6) + Might);
        EnemyHP = Math.Max(0, EnemyHP - dmg);
        AddLog("挥剑攻击造成 " + dmg + " 点伤害！敌人生命：" + EnemyHP + "。");

        if (EnemyHP <= 0)
        {
            Won = true;
            Combat = false;
            AddLog("击败敌人！战斗胜利。");
        }
    }

    public float Cast(int principle, int power, float distance)
    {
        string reason = ValidateCast(principle, power, distance, checkCombatAndRange: true);
        if (reason != null)
        {
            AddLog("施法失败：" + reason);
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
            AddLog("施放炽焰火球（" + power + "阶），造成 " + dmg + " 点伤害！敌人生命：" + EnemyHP + "。");
            if (EnemyHP <= 0)
            {
                Won = true;
                Combat = false;
                AddLog("击败敌人！战斗胜利。");
            }
            return 0f;
        }

        if (principle == 1)
        {
            float push = power * 2.0f + Willpower * 0.5f;
            AddLog("施放疾风推击（" + power + "阶），将目标击退 " + push.ToString("0.0") + " 米。");
            return push;
        }

        int heal = power * 4 + Focus;
        int prevHp = HP;
        HP = Math.Min(BaseMaxHP, HP + heal);
        int actualHeal = HP - prevHp;
        AddLog("施放生命愈合（" + power + "阶），恢复 " + actualHeal + " 点生命。当前生命：" + HP + "/" + BaseMaxHP + "。");
        return 0f;
    }

    public string Preview(int principle, int power)
    {
        if (principle < 0 || principle > 2 || power < 1 || power > 3)
        {
            return "无效术式（法则需为 0..2，阶位需为 1..3）。";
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
            effect = minDmg + "-" + maxDmg + " 伤害";
        }
        else if (principle == 1)
        {
            float push = power * 2.0f + Willpower * 0.5f;
            effect = "击退 " + push.ToString("0.0") + " 米";
        }
        else
        {
            int heal = power * 4 + Focus;
            effect = "恢复 +" + heal + " 生命";
        }

        string reason = ValidateCast(principle, power, 0f, checkCombatAndRange: false);
        string status = reason == null ? "可施放" : "受阻：" + reason;

        return name + " " + power + "阶 [" + effect + "] | 需浓度 " + reqDensity.ToString("0.0")
            + "，精力 " + stamCost + "，控制 " + (power + principle) + "，行动点 " + apCost + " | " + status;
    }

    private string ValidateCast(int principle, int power, float distance, bool checkCombatAndRange)
    {
        if (principle < 0 || principle > 2)
        {
            return "无效法则 " + principle + "（应为 0..2）。";
        }

        if (power < 1 || power > 3)
        {
            return "无效阶位 " + power + "（应为 1..3）。";
        }

        if (Lost || HP <= 0)
        {
            return "已战败，无法施法。";
        }

        if (principle != 2 && !Combat)
        {
            return GetPrincipleName(principle) + "只能在战斗中施放。";
        }

        if (Combat && (Won || Lost))
        {
            return "战斗已结束。";
        }

        if (Combat && AP < 1)
        {
            return "行动点不足（需要 1 点）。";
        }

        int stamCost = GetStaminaCost(power);
        if (Stamina < stamCost)
        {
            return "精力不足（需要 " + stamCost + "，当前 " + Stamina + "）。";
        }

        float reqDensity = GetRequiredDensity(power);
        if (power + principle > Control) return "控制力不足。";
        if (reqDensity > Throughput) return "魔力通量不足。";
        if (Density + 0.0001f < reqDensity)
        {
            return "魔力浓度不足（需要 " + reqDensity.ToString("0.0") + "，当前 " + Density.ToString("0.0") + "）。";
        }

        if (checkCombatAndRange && principle != 2 && distance > CastRange)
        {
            return "目标超出射程（" + distance.ToString("0.0") + " 米 > " + CastRange.ToString("0.0") + " 米）。";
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

    private float GetRequiredDensity(int power)
    {
        return (3 * power - 1) / Math.Max(.01f, Efficiency);
    }

    private static int GetStaminaCost(int power)
    {
        return 1 + power * 2;
    }

    private static string GetPrincipleName(int principle)
    {
        if (principle == 0) return "炽焰火球";
        if (principle == 1) return "疾风推击";
        return "生命愈合";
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
