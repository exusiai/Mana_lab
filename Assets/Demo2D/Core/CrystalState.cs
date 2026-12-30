using System;

namespace Manalab.Core
{
    /// <summary>
    /// Mana Crystal physical state aligned with Unified Mana Theory V1.2.
    /// Only two core physical properties: Purity and Hardness (plus Volume for total Capacity).
    /// Sealed/Open is a state, not an extra physical property.
    /// Breaking releases stored Mana as a local concentration burst (never auto-explodes).
    /// </summary>
    public sealed class CrystalState
    {
        public string EntityId { get; }
        public float Purity { get; }
        public float Hardness { get; }
        public float Volume { get; }

        public float Capacity => Volume * Purity;
        public float StoredMana { get; private set; }
        public bool IsSealed { get; private set; }
        public bool IsBroken { get; private set; }

        public CrystalState(
            string entityId,
            float purity = 0.8f,
            float volume = 25f,
            float hardness = 2f,
            float initialFillRatio = 0.8f,
            bool isSealed = true)
        {
            if (string.IsNullOrWhiteSpace(entityId))
            {
                throw new ArgumentException("EntityId cannot be null or whitespace.", nameof(entityId));
            }

            EntityId = entityId;
            Purity = Math.Max(0.01f, purity);
            Volume = Math.Max(0.01f, volume);
            Hardness = Math.Max(0.01f, hardness);
            IsSealed = isSealed;
            IsBroken = false;

            float ratio = Math.Max(0f, Math.Min(1f, initialFillRatio));
            StoredMana = Capacity * ratio;
        }

        /// <summary>Toggles Sealed/Open state. Returns false if the crystal is already broken.</summary>
        public bool ToggleSeal()
        {
            if (IsBroken) return false;
            IsSealed = !IsSealed;
            return true;
        }

        /// <summary>
        /// Natural Mana exchange driven by concentration gradient between crystal and environment.
        /// Positive return value means Mana flowed OUT into the environment; negative means absorbed.
        /// </summary>
        public float TickExchange(float seconds, float ambientDensity, float exchangeRate = 0.25f)
        {
            if (seconds <= 0f || IsSealed || IsBroken) return 0f;

            float capacity = Math.Max(1f, Capacity);
            float crystalPotential = (StoredMana / capacity) * 10f;
            float gradient = crystalPotential - Math.Max(0f, ambientDensity);
            float maxDelta = gradient * Math.Min(capacity / 10f, Math.Max(0f, exchangeRate) * seconds);

            float before = StoredMana;
            StoredMana = Math.Max(0f, Math.Min(capacity, StoredMana - maxDelta));
            return before - StoredMana;
        }

        /// <summary>
        /// Shatters the crystal and returns the released Mana amount for local Mana Burst density.
        /// </summary>
        public float BreakBurst()
        {
            if (IsBroken) return 0f;
            IsBroken = true;
            IsSealed = false;
            float released = StoredMana;
            StoredMana = 0f;
            return released;
        }
    }
}
