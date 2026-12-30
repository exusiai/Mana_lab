using System;

namespace Manalab.Core
{
    /// <summary>
    /// Eight equal base attributes aligned with Worldbuilding character design.
    /// Zero UnityEngine dependency.
    /// </summary>
    public sealed class Attributes
    {
        public int Strength { get; set; } = 1;
        public int Dexterity { get; set; } = 1;
        public int Constitution { get; set; } = 1;
        public int Intelligence { get; set; } = 1;
        public int Perception { get; set; } = 1;
        public int Willpower { get; set; } = 1;
        public int Ingenuity { get; set; } = 1;
        public int Charisma { get; set; } = 1;

        public Attributes Clone()
        {
            return new Attributes
            {
                Strength = Strength,
                Dexterity = Dexterity,
                Constitution = Constitution,
                Intelligence = Intelligence,
                Perception = Perception,
                Willpower = Willpower,
                Ingenuity = Ingenuity,
                Charisma = Charisma
            };
        }
    }

    /// <summary>
    /// Minimal pure-C# character state separating Physical Stamina from Mental Stamina.
    /// </summary>
    public sealed class CharacterState
    {
        public string EntityId { get; }
        public string DisplayName { get; set; }
        public Attributes Stats { get; }

        public int MaxHP { get; set; }
        public int HP { get; set; }

        /// <summary>Body exertion for melee, sprinting, carrying, and physical actions.</summary>
        public int MaxPhysicalStamina { get; set; }
        public int PhysicalStamina { get; set; }

        /// <summary>Independent cognitive budget for constructing, holding, and controlling spells.</summary>
        public int MaxMentalStamina { get; set; }
        public int MentalStamina { get; set; }

        public int Gold { get; set; }
        public string EquippedWeaponId { get; set; }

        public bool IsDown => HP <= 0;

        public CharacterState(
            string entityId,
            string displayName,
            int maxHP = 30,
            int maxPhysicalStamina = 20,
            int maxMentalStamina = 20,
            Attributes stats = null)
        {
            if (string.IsNullOrWhiteSpace(entityId))
            {
                throw new ArgumentException("EntityId cannot be null or whitespace.", nameof(entityId));
            }

            EntityId = entityId;
            DisplayName = string.IsNullOrWhiteSpace(displayName) ? entityId : displayName;
            Stats = stats ?? new Attributes();

            MaxHP = Math.Max(1, maxHP);
            HP = MaxHP;
            MaxPhysicalStamina = Math.Max(0, maxPhysicalStamina);
            PhysicalStamina = MaxPhysicalStamina;
            MaxMentalStamina = Math.Max(0, maxMentalStamina);
            MentalStamina = MaxMentalStamina;
            EquippedWeaponId = string.Empty;
        }

        public int ApplyDamage(int amount)
        {
            if (amount <= 0) return 0;
            int before = HP;
            HP = Math.Max(0, HP - amount);
            return before - HP;
        }

        public int Heal(int amount)
        {
            if (amount <= 0) return 0;
            int before = HP;
            HP = Math.Min(MaxHP, HP + amount);
            return HP - before;
        }

        public bool SpendPhysicalStamina(int amount)
        {
            if (amount < 0) throw new ArgumentOutOfRangeException(nameof(amount));
            if (PhysicalStamina < amount) return false;
            PhysicalStamina -= amount;
            return true;
        }

        public bool SpendMentalStamina(int amount)
        {
            if (amount < 0) throw new ArgumentOutOfRangeException(nameof(amount));
            if (MentalStamina < amount) return false;
            MentalStamina -= amount;
            return true;
        }
    }
}
