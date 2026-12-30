using System;
using System.Collections.Generic;

namespace Manalab.Core
{
    /// <summary>
    /// Engine-agnostic key-value blackboard for shared world state (flags and counters).
    /// Supports deterministic checks for quests, interactions, and host-client sync.
    /// </summary>
    public sealed class WorldState
    {
        private readonly Dictionary<string, bool> _flags = new Dictionary<string, bool>(StringComparer.Ordinal);
        private readonly Dictionary<string, int> _counters = new Dictionary<string, int>(StringComparer.Ordinal);

        /// <summary>Monotonically increasing revision bumped whenever any value actually changes.</summary>
        public int Version { get; private set; }

        public bool GetFlag(string key)
        {
            ValidateKey(key);
            return _flags.TryGetValue(key, out bool value) && value;
        }

        public bool HasFlag(string key)
        {
            ValidateKey(key);
            return _flags.ContainsKey(key);
        }

        /// <summary>Sets a flag. Returns true if the value changed.</summary>
        public bool SetFlag(string key, bool value)
        {
            ValidateKey(key);
            if (_flags.TryGetValue(key, out bool current) && current == value)
            {
                return false;
            }

            _flags[key] = value;
            Version++;
            return true;
        }

        public int GetCounter(string key)
        {
            ValidateKey(key);
            return _counters.TryGetValue(key, out int value) ? value : 0;
        }

        /// <summary>Sets a counter. Returns true if the value changed.</summary>
        public bool SetCounter(string key, int value)
        {
            ValidateKey(key);
            if (_counters.TryGetValue(key, out int current) && current == value)
            {
                return false;
            }

            _counters[key] = value;
            Version++;
            return true;
        }

        public int AddCounter(string key, int delta)
        {
            ValidateKey(key);
            int next = GetCounter(key) + delta;
            if (delta != 0 || !_counters.ContainsKey(key))
            {
                _counters[key] = next;
                Version++;
            }

            return next;
        }

        public WorldStateSnapshot CreateSnapshot()
        {
            return new WorldStateSnapshot(
                Version,
                new Dictionary<string, bool>(_flags, StringComparer.Ordinal),
                new Dictionary<string, int>(_counters, StringComparer.Ordinal));
        }

        public void ApplySnapshot(WorldStateSnapshot snapshot)
        {
            if (snapshot == null) throw new ArgumentNullException(nameof(snapshot));

            _flags.Clear();
            foreach (var pair in snapshot.Flags)
            {
                _flags[pair.Key] = pair.Value;
            }

            _counters.Clear();
            foreach (var pair in snapshot.Counters)
            {
                _counters[pair.Key] = pair.Value;
            }

            Version = snapshot.Version;
        }

        private static void ValidateKey(string key)
        {
            if (string.IsNullOrWhiteSpace(key))
            {
                throw new ArgumentException("WorldState key cannot be null or whitespace.", nameof(key));
            }
        }
    }

    public sealed class WorldStateSnapshot
    {
        public int Version { get; }
        public IReadOnlyDictionary<string, bool> Flags { get; }
        public IReadOnlyDictionary<string, int> Counters { get; }

        public WorldStateSnapshot(
            int version,
            IReadOnlyDictionary<string, bool> flags,
            IReadOnlyDictionary<string, int> counters)
        {
            Version = version;
            Flags = flags ?? throw new ArgumentNullException(nameof(flags));
            Counters = counters ?? throw new ArgumentNullException(nameof(counters));
        }
    }
}
