using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

public partial class Frontier
{
    SpellFxRunner spellFxRunner;

    void PlaySpellFx(int principle, int power, Vector3 source, Vector3 target)
    {
        EnsureSpellFxRunner().Play(Mathf.Clamp(principle, 0, 2), Mathf.Clamp(power, 1, 3), source, target);
    }

#if UNITY_EDITOR
    public void PreviewSpellFx(int principle, float progress)
    {
        int clampedPrinciple = Mathf.Clamp(principle, 0, 2);
        int clampedPower = Mathf.Clamp(power, 1, 3);
        Vector3 src = Position;
        Vector3 dst = clampedPrinciple == 2 ? src : src + Vector3.forward * 4f;
        EnsureSpellFxRunner().Preview(clampedPrinciple, clampedPower, src, dst, Mathf.Clamp01(progress));
    }
#endif

    SpellFxRunner EnsureSpellFxRunner()
    {
        if (spellFxRunner != null) return spellFxRunner;
        var host = new GameObject("SpellFxSystem");
        host.transform.SetParent(transform, false);
        spellFxRunner = host.AddComponent<SpellFxRunner>();
        return spellFxRunner;
    }

    sealed class SpellFxRunner : MonoBehaviour
    {
        const float SpellDuration = 1.2f;

        static readonly int ColorId = Shader.PropertyToID("_Color");
        static readonly int CoreColorId = Shader.PropertyToID("_CoreColor");
        static readonly int GlowId = Shader.PropertyToID("_Glow");
        static readonly int ModeId = Shader.PropertyToID("_Mode");

        readonly List<SpellInstance> active = new List<SpellInstance>();
        readonly List<Object> ownedAssets = new List<Object>();
        MaterialPropertyBlock propBlock;

        SpellInstance previewInstance;
        int previewPrinciple = -1;
        int previewPower = -1;
        Vector3 previewSource;
        Vector3 previewTarget;

        bool initialized;
        Material matAlpha;
        Material matAdditive;

        Mesh ringMesh;
        Mesh wideRingMesh;
        Mesh starHexMesh;
        Mesh starOctMesh;
        Mesh lotusSigilMesh;
        Mesh runeRingMesh;
        Mesh cylinderAuraMesh;
        Mesh orbMesh;
        Mesh moteMesh;
        Mesh spikeMesh;
        Mesh crescentMesh;
        Mesh helicalRibbonMeshA;
        Mesh helicalRibbonMeshB;

        void EnsureInitialized()
        {
            if (initialized) return;
            Shader shader = Resources.Load<Shader>("SpellFx");
            if (!shader || !shader.isSupported)
                throw new System.InvalidOperationException("施法特效着色器不可用：Resources/SpellFx");
            propBlock = new MaterialPropertyBlock();

            matAlpha = new Material(shader);
            matAlpha.name = "SpellFx_Alpha";
            matAlpha.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
            matAlpha.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
            matAlpha.renderQueue = 3000;
            ownedAssets.Add(matAlpha);

            matAdditive = new Material(shader);
            matAdditive.name = "SpellFx_Additive";
            matAdditive.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
            matAdditive.SetFloat("_DstBlend", (float)BlendMode.One);
            matAdditive.renderQueue = 3010;
            ownedAssets.Add(matAdditive);

            ringMesh = TrackMesh(BuildAnnulusMesh(0.90f, 1.00f, 48));
            wideRingMesh = TrackMesh(BuildAnnulusMesh(0.58f, 1.00f, 48));
            starHexMesh = TrackMesh(BuildPolygonStarMesh(3, 2, 0.72f, 0.042f));
            starOctMesh = TrackMesh(BuildPolygonStarMesh(4, 2, 0.74f, 0.040f));
            lotusSigilMesh = TrackMesh(BuildLotusSigilMesh(6, 0.66f, 0.048f));
            runeRingMesh = TrackMesh(BuildRuneRingMesh(12, 0.77f, 0.89f, 0.022f));
            cylinderAuraMesh = TrackMesh(BuildCylinderAuraMesh(1.0f, 1.0f, 32));
            orbMesh = TrackMesh(BuildSphereMesh(16, 12));
            moteMesh = TrackMesh(BuildDiamondMoteMesh(0.45f, 1.0f));
            spikeMesh = TrackMesh(BuildSpikeMesh(0.28f, 1.0f));
            crescentMesh = TrackMesh(BuildCrescentMesh(116f, 0.88f, 0.24f, 22));
            helicalRibbonMeshA = TrackMesh(BuildHelicalRibbonMesh(48, 1.35f, 0.20f, 0.68f, 0.14f, 0f));
            helicalRibbonMeshB = TrackMesh(BuildHelicalRibbonMesh(48, 1.75f, 0.14f, 0.52f, 0.10f, 1.2f));
            initialized = true;
        }

        Mesh TrackMesh(Mesh mesh)
        {
            ownedAssets.Add(mesh);
            return mesh;
        }

        public void Play(int principle, int power, Vector3 source, Vector3 target)
        {
            EnsureInitialized();
            var instance = CreateInstance(principle, power, source, target, "SpellFx");
            instance.Evaluate(0f, propBlock);
            active.Add(instance);
        }

        public void Preview(int principle, int power, Vector3 source, Vector3 target, float progress)
        {
            EnsureInitialized();
            bool same = previewInstance != null && previewInstance.Root != null
                && previewPrinciple == principle && previewPower == power
                && (previewSource - source).sqrMagnitude < 0.0001f
                && (previewTarget - target).sqrMagnitude < 0.0001f;

            if (!same)
            {
                ClearPreview();
                previewInstance = CreateInstance(principle, power, source, target, "SpellFx_Preview");
                previewPrinciple = principle;
                previewPower = power;
                previewSource = source;
                previewTarget = target;
            }

            previewInstance.Evaluate(progress, propBlock);
        }

        void ClearPreview()
        {
            if (previewInstance != null && previewInstance.Root != null)
            {
                previewInstance.Root.SetActive(false);
                DestroyObjectSafe(previewInstance.Root);
            }
            previewInstance = null;
            previewPrinciple = -1;
            previewPower = -1;
        }

        void Update()
        {
            if (active.Count == 0) return;
            float dt = Time.deltaTime;
            for (int i = active.Count - 1; i >= 0; i--)
            {
                var inst = active[i];
                inst.Age += dt;
                if (inst.Age >= SpellDuration)
                {
                    if (inst.Root != null) DestroyObjectSafe(inst.Root);
                    active.RemoveAt(i);
                }
                else
                {
                    inst.Evaluate(inst.Age / SpellDuration, propBlock);
                }
            }
        }

        void OnDestroy()
        {
            ClearPreview();
            for (int i = 0; i < active.Count; i++)
            {
                if (active[i].Root != null) DestroyObjectSafe(active[i].Root);
            }
            active.Clear();

            for (int i = 0; i < ownedAssets.Count; i++)
            {
                DestroyObjectSafe(ownedAssets[i]);
            }
            ownedAssets.Clear();
            initialized = false;
        }

        static void DestroyObjectSafe(Object obj)
        {
            if (obj == null) return;
            if (Application.isPlaying) Destroy(obj);
            else DestroyImmediate(obj);
        }

        FxPart AddPart(Transform parent, string name, Mesh mesh, bool additive)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var mf = go.AddComponent<MeshFilter>();
            mf.sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = additive ? matAdditive : matAlpha;
            mr.shadowCastingMode = ShadowCastingMode.Off;
            mr.receiveShadows = false;
            mr.lightProbeUsage = LightProbeUsage.Off;
            mr.reflectionProbeUsage = ReflectionProbeUsage.Off;
            return new FxPart { Transform = go.transform, Renderer = mr };
        }

        SpellInstance CreateInstance(int principle, int power, Vector3 source, Vector3 target, string label)
        {
            var root = new GameObject($"{label}_P{principle}_Pow{power}");
            root.transform.SetParent(transform, false);

            var inst = new SpellInstance
            {
                Root = root,
                Principle = principle,
                Power = power,
                PowerScale = 0.78f + 0.22f * power,
                Source = source,
                Target = principle == 2 ? source : target
            };

            // Build caster magic circle (shared structure across all principles, themed per principle)
            var circleRoot = new GameObject("MagicCircle").transform;
            circleRoot.SetParent(root.transform, false);
            circleRoot.position = source + Vector3.up * 0.08f;
            inst.CircleRoot = circleRoot;
            inst.CircleOuterRing = AddPart(circleRoot, "OuterRing", ringMesh, false);
            inst.CircleOuterGlow = AddPart(circleRoot, "OuterGlow", wideRingMesh, true);
            inst.CircleRuneRing = AddPart(circleRoot, "RuneRing", runeRingMesh, false);
            inst.CircleInnerStar = AddPart(circleRoot, "InnerStar",
                principle == 1 ? starOctMesh : starHexMesh, false);
            inst.CircleInnerRing = AddPart(circleRoot, "InnerRing", ringMesh, true);
            inst.CircleSkirt = AddPart(circleRoot, "AuraSkirt", cylinderAuraMesh, true);

            if (principle == 0)
            {
                // Fireball projectile + trail + impact burst
                inst.FireCore = AddPart(root.transform, "FireCore", orbMesh, false);
                inst.FireHalo = AddPart(root.transform, "FireHalo", orbMesh, true);
                inst.FireOrbitA = AddPart(root.transform, "FireOrbitA", wideRingMesh, true);
                inst.FireOrbitB = AddPart(root.transform, "FireOrbitB", wideRingMesh, true);
                inst.FireTrailA = AddPart(root.transform, "FireTrailA", spikeMesh, false);
                inst.FireTrailB = AddPart(root.transform, "FireTrailB", spikeMesh, true);

                inst.TrailEmbers = new FxPart[10];
                for (int i = 0; i < inst.TrailEmbers.Length; i++)
                    inst.TrailEmbers[i] = AddPart(root.transform, "TrailEmber_" + i, moteMesh, (i & 1) == 1);

                inst.ImpactFlash = AddPart(root.transform, "ImpactFlash", orbMesh, false);
                inst.ImpactHalo = AddPart(root.transform, "ImpactHalo", orbMesh, true);
                inst.ImpactGroundRing = AddPart(root.transform, "ImpactGroundRing", wideRingMesh, false);
                inst.ImpactGroundGlow = AddPart(root.transform, "ImpactGroundGlow", wideRingMesh, true);
                inst.ImpactTiltRing = AddPart(root.transform, "ImpactTiltRing", ringMesh, true);

                inst.BurstSpikes = new FxPart[12];
                for (int i = 0; i < inst.BurstSpikes.Length; i++)
                    inst.BurstSpikes[i] = AddPart(root.transform, "BurstSpike_" + i, spikeMesh, (i & 1) == 0);

                inst.BurstEmbers = new FxPart[14];
                for (int i = 0; i < inst.BurstEmbers.Length; i++)
                    inst.BurstEmbers[i] = AddPart(root.transform, "BurstEmber_" + i, moteMesh, true);
            }
            else if (principle == 1)
            {
                // Directional turquoise swirling wind ribbons + crescent gusts + wisps
                inst.WindRibbons = new FxPart[5];
                for (int i = 0; i < inst.WindRibbons.Length; i++)
                {
                    bool useB = (i & 1) == 1;
                    inst.WindRibbons[i] = AddPart(root.transform, "WindRibbon_" + i,
                        useB ? helicalRibbonMeshB : helicalRibbonMeshA, useB);
                }

                inst.WindCrescents = new FxPart[3];
                for (int i = 0; i < inst.WindCrescents.Length; i++)
                    inst.WindCrescents[i] = AddPart(root.transform, "WindCrescent_" + i, crescentMesh, i == 1);

                inst.WindWisps = new FxPart[14];
                for (int i = 0; i < inst.WindWisps.Length; i++)
                    inst.WindWisps[i] = AddPart(root.transform, "WindWisp_" + i, moteMesh, (i & 1) == 0);

                inst.WindTargetRing = AddPart(root.transform, "WindTargetRing", wideRingMesh, false);
                inst.WindTargetGlow = AddPart(root.transform, "WindTargetGlow", ringMesh, true);
            }
            else
            {
                // Self heal: gold healing sigil + rising halos + sanctuary aura + rising green motes
                inst.HealLotusSigil = AddPart(circleRoot, "HealLotusSigil", lotusSigilMesh, false);
                inst.HealLotusGlow = AddPart(circleRoot, "HealLotusGlow", lotusSigilMesh, true);
                inst.HealRisingRing = AddPart(root.transform, "HealRisingRing", ringMesh, false);
                inst.HealRisingGlow = AddPart(root.transform, "HealRisingGlow", wideRingMesh, true);
                inst.HealCrest = AddPart(root.transform, "HealCrest", lotusSigilMesh, true);
                inst.HealPillar = AddPart(root.transform, "HealPillar", cylinderAuraMesh, true);
                inst.HealPulseRing = AddPart(root.transform, "HealPulseRing", wideRingMesh, true);

                inst.HealMotes = new FxPart[22];
                for (int i = 0; i < inst.HealMotes.Length; i++)
                    inst.HealMotes[i] = AddPart(root.transform, "HealMote_" + i, moteMesh, (i % 3) != 0);
            }

            return inst;
        }

        struct FxPart
        {
            public Transform Transform;
            public MeshRenderer Renderer;

            public void SetVisible(bool visible)
            {
                if (Renderer.enabled != visible) Renderer.enabled = visible;
            }

            public void Apply(MaterialPropertyBlock block, Color color, Color core, float glow, float mode)
            {
                bool visible = color.a > 0.005f;
                SetVisible(visible);
                if (!visible) return;
                block.SetColor(ColorId, color);
                block.SetColor(CoreColorId, core);
                block.SetFloat(GlowId, glow);
                block.SetFloat(ModeId, mode);
                Renderer.SetPropertyBlock(block);
            }
        }

        sealed class SpellInstance
        {
            public GameObject Root;
            public int Principle;
            public int Power;
            public float PowerScale;
            public Vector3 Source;
            public Vector3 Target;
            public float Age;

            // Caster magic circle
            public Transform CircleRoot;
            public FxPart CircleOuterRing;
            public FxPart CircleOuterGlow;
            public FxPart CircleRuneRing;
            public FxPart CircleInnerStar;
            public FxPart CircleInnerRing;
            public FxPart CircleSkirt;

            // Fireball (0)
            public FxPart FireCore;
            public FxPart FireHalo;
            public FxPart FireOrbitA;
            public FxPart FireOrbitB;
            public FxPart FireTrailA;
            public FxPart FireTrailB;
            public FxPart[] TrailEmbers;
            public FxPart ImpactFlash;
            public FxPart ImpactHalo;
            public FxPart ImpactGroundRing;
            public FxPart ImpactGroundGlow;
            public FxPart ImpactTiltRing;
            public FxPart[] BurstSpikes;
            public FxPart[] BurstEmbers;

            // Wind Push (1)
            public FxPart[] WindRibbons;
            public FxPart[] WindCrescents;
            public FxPart[] WindWisps;
            public FxPart WindTargetRing;
            public FxPart WindTargetGlow;

            // Self Heal (2)
            public FxPart HealLotusSigil;
            public FxPart HealLotusGlow;
            public FxPart HealRisingRing;
            public FxPart HealRisingGlow;
            public FxPart HealCrest;
            public FxPart HealPillar;
            public FxPart HealPulseRing;
            public FxPart[] HealMotes;

            public void Evaluate(float t, MaterialPropertyBlock block)
            {
                t = Mathf.Clamp01(t);
                EvaluateMagicCircle(t, block);

                if (Principle == 0) EvaluateFireball(t, block);
                else if (Principle == 1) EvaluateWind(t, block);
                else EvaluateHeal(t, block);
            }

            void EvaluateMagicCircle(float t, MaterialPropertyBlock block)
            {
                float radius = 1.38f * PowerScale;
                float appear = EaseOutBack(Mathf.Clamp01(t / 0.14f));
                float fadeOut = 1f - SmoothStep(0.76f, 1.0f, t);
                float expandOut = 1f + 0.12f * SmoothStep(0.76f, 1.0f, t);
                float scale = radius * appear * expandOut;
                float alpha = Mathf.Clamp01(t / 0.08f) * fadeOut;

                Color primary;
                Color accent;
                Color core;
                if (Principle == 0)
                {
                    primary = new Color(1.00f, 0.45f, 0.10f, 0.94f * alpha);
                    accent = new Color(1.00f, 0.72f, 0.24f, 0.85f * alpha);
                    core = new Color(1.00f, 0.95f, 0.74f, 1f);
                }
                else if (Principle == 1)
                {
                    primary = new Color(0.10f, 0.86f, 0.82f, 0.94f * alpha);
                    accent = new Color(0.36f, 0.95f, 1.00f, 0.82f * alpha);
                    core = new Color(0.86f, 1.00f, 1.00f, 1f);
                }
                else
                {
                    primary = new Color(1.00f, 0.80f, 0.22f, 0.96f * alpha);
                    accent = new Color(0.28f, 0.96f, 0.56f, 0.82f * alpha);
                    core = new Color(1.00f, 0.98f, 0.82f, 1f);
                }

                float pulse = 1f + 0.06f * Mathf.Sin(t * Mathf.PI * 6f);
                CircleRoot.position = Source + Vector3.up * 0.08f;

                CircleOuterRing.Transform.localScale = new Vector3(scale, 1f, scale);
                CircleOuterRing.Transform.localRotation = Quaternion.Euler(0f, t * 55f, 0f);
                CircleOuterRing.Apply(block, primary, core, 1.45f * pulse, 0f);

                CircleOuterGlow.Transform.localScale = new Vector3(scale * 1.12f, 1f, scale * 1.12f);
                CircleOuterGlow.Transform.localRotation = Quaternion.Euler(0f, -t * 35f, 0f);
                CircleOuterGlow.Apply(block, WithAlpha(accent, 0.52f * alpha), core, 1.55f, 1f);

                CircleRuneRing.Transform.localScale = new Vector3(scale, 1f, scale);
                CircleRuneRing.Transform.localRotation = Quaternion.Euler(0f, -t * 82f, 0f);
                CircleRuneRing.Apply(block, WithAlpha(core, 0.92f * alpha), core, 1.55f, 0f);

                CircleInnerStar.Transform.localScale = new Vector3(scale, 1f, scale);
                CircleInnerStar.Transform.localRotation = Quaternion.Euler(0f, t * 68f, 0f);
                CircleInnerStar.Apply(block, WithAlpha(accent, 0.90f * alpha), core, 1.50f, 0f);

                CircleInnerRing.Transform.localScale = new Vector3(scale * 0.58f, 1f, scale * 0.58f);
                CircleInnerRing.Transform.localRotation = Quaternion.Euler(0f, -t * 90f, 0f);
                CircleInnerRing.Apply(block, WithAlpha(primary, 0.72f * alpha), core, 1.60f, 0f);

                float skirtH = 0.58f * PowerScale * appear;
                CircleSkirt.Transform.localPosition = Vector3.zero;
                CircleSkirt.Transform.localScale = new Vector3(scale * 0.96f, skirtH, scale * 0.96f);
                CircleSkirt.Transform.localRotation = Quaternion.Euler(0f, t * 48f, 0f);
                CircleSkirt.Apply(block, WithAlpha(accent, 0.36f * alpha), core, 1.35f, 1f);
            }

            void EvaluateFireball(float t, MaterialPropertyBlock block)
            {
                Vector3 startPos = Source + Vector3.up * 1.18f;
                Vector3 endPos = Target + Vector3.up * 1.05f;
                float dist = Vector3.Distance(startPos, endPos);
                float arcHeight = Mathf.Clamp(dist * 0.14f, 0.35f, 1.15f);

                const float launchT = 0.13f;
                const float impactT = 0.56f;

                Color whiteGold = new Color(1.00f, 0.97f, 0.80f, 1f);
                Color vividOrange = new Color(1.00f, 0.48f, 0.10f, 1f);
                Color deepFlame = new Color(0.92f, 0.20f, 0.06f, 1f);
                Color warmGold = new Color(1.00f, 0.78f, 0.26f, 1f);

                // Projectile phase (charge + flight)
                bool projectileVisible = t <= impactT + 0.04f;
                if (projectileVisible)
                {
                    float charge = EaseOutCubic(Mathf.Clamp01(t / launchT));
                    float flightU = Mathf.Clamp01((t - launchT) / (impactT - launchT));
                    float easedU = flightU * flightU * (1.6f - 0.6f * flightU);
                    float vanish = 1f - SmoothStep(impactT - 0.02f, impactT + 0.04f, t);

                    Vector3 pos = SampleArc(startPos, endPos, arcHeight, easedU);
                    Vector3 prevPos = SampleArc(startPos, endPos, arcHeight, Mathf.Max(0f, easedU - 0.04f));
                    Vector3 vel = pos - prevPos;
                    Vector3 dir = vel.sqrMagnitude > 0.00001f ? vel.normalized : (endPos - startPos).normalized;
                    if (dir.sqrMagnitude < 0.001f) dir = Vector3.forward;

                    float coreSize = (0.34f + 0.05f * Mathf.Sin(t * 42f)) * PowerScale * charge;
                    FireCore.Transform.position = pos;
                    FireCore.Transform.localScale = Vector3.one * coreSize;
                    FireCore.Apply(block, WithAlpha(vividOrange, 0.98f * vanish), whiteGold, 1.85f, 2f);

                    FireHalo.Transform.position = pos;
                    FireHalo.Transform.localScale = Vector3.one * (coreSize * 1.85f);
                    FireHalo.Apply(block, WithAlpha(deepFlame, 0.62f * vanish), warmGold, 1.70f, 2f);

                    Quaternion look = Quaternion.LookRotation(dir, Vector3.up);
                    FireOrbitA.Transform.position = pos;
                    FireOrbitA.Transform.rotation = look * Quaternion.Euler(70f, t * 540f, 25f);
                    FireOrbitA.Transform.localScale = Vector3.one * (coreSize * 1.65f);
                    FireOrbitA.Apply(block, WithAlpha(warmGold, 0.68f * vanish), whiteGold, 1.60f, 1f);

                    FireOrbitB.Transform.position = pos;
                    FireOrbitB.Transform.rotation = look * Quaternion.Euler(-65f, -t * 480f, 110f);
                    FireOrbitB.Transform.localScale = Vector3.one * (coreSize * 1.45f);
                    FireOrbitB.Apply(block, WithAlpha(vividOrange, 0.62f * vanish), whiteGold, 1.60f, 1f);

                    // Warm tapered trail wake stretching behind the fireball
                    float trailLen = Mathf.Lerp(0.35f, 2.35f * PowerScale, Mathf.Clamp01(flightU * 2.2f));
                    float trailWidth = coreSize * 1.05f;
                    Quaternion backRot = Quaternion.LookRotation(-dir, Vector3.up);

                    FireTrailA.Transform.position = pos - dir * (coreSize * 0.2f);
                    FireTrailA.Transform.rotation = backRot * Quaternion.Euler(0f, 0f, t * 320f);
                    FireTrailA.Transform.localScale = new Vector3(trailWidth, trailWidth, trailLen);
                    FireTrailA.Apply(block, WithAlpha(vividOrange, 0.80f * vanish), warmGold, 1.55f, 1f);

                    FireTrailB.Transform.position = pos - dir * (coreSize * 0.15f);
                    FireTrailB.Transform.rotation = backRot * Quaternion.Euler(0f, 0f, 45f - t * 240f);
                    FireTrailB.Transform.localScale = new Vector3(trailWidth * 1.35f, trailWidth * 1.35f, trailLen * 1.18f);
                    FireTrailB.Apply(block, WithAlpha(deepFlame, 0.55f * vanish), warmGold, 1.65f, 1f);

                    // Trailing ember motes along the flight arc
                    Vector3 right = Vector3.Cross(Vector3.up, dir).normalized;
                    if (right.sqrMagnitude < 0.01f) right = Vector3.right;
                    Vector3 up = Vector3.Cross(dir, right);

                    for (int i = 0; i < TrailEmbers.Length; i++)
                    {
                        float lag = (i + 1) * 0.045f;
                        float eu = easedU - lag;
                        if (eu <= 0.001f || flightU <= 0.01f)
                        {
                            TrailEmbers[i].SetVisible(false);
                            continue;
                        }
                        float frac = (float)i / TrailEmbers.Length;
                        float angle = i * 2.39996f + t * 9f;
                        float spread = (0.14f + 0.34f * frac) * PowerScale;
                        Vector3 ep = SampleArc(startPos, endPos, arcHeight, eu)
                            + (right * Mathf.Cos(angle) + up * Mathf.Sin(angle)) * spread
                            + Vector3.up * (frac * 0.24f);
                        float s = (0.15f - 0.08f * frac) * PowerScale;
                        Color c = Color.Lerp(warmGold, deepFlame, frac);
                        c.a = (1f - frac * 0.85f) * 0.90f * vanish;
                        TrailEmbers[i].Transform.position = ep;
                        TrailEmbers[i].Transform.rotation = Quaternion.LookRotation(dir, Vector3.up) * Quaternion.Euler(90f, 0f, angle * 57.3f);
                        TrailEmbers[i].Transform.localScale = new Vector3(s, s * 2.1f, s);
                        TrailEmbers[i].Apply(block, c, whiteGold, 1.65f, 0f);
                    }
                }
                else
                {
                    FireCore.SetVisible(false);
                    FireHalo.SetVisible(false);
                    FireOrbitA.SetVisible(false);
                    FireOrbitB.SetVisible(false);
                    FireTrailA.SetVisible(false);
                    FireTrailB.SetVisible(false);
                    for (int i = 0; i < TrailEmbers.Length; i++) TrailEmbers[i].SetVisible(false);
                }

                // Impact burst phase
                if (t >= impactT - 0.02f)
                {
                    float u = Mathf.Clamp01((t - (impactT - 0.02f)) / (1f - (impactT - 0.02f)));
                    float burstEase = EaseOutCubic(u);
                    float burstFade = 1f - SmoothStep(0.28f, 1.0f, u);
                    float flashFade = 1f - SmoothStep(0.12f, 0.72f, u);

                    float flashScale = Mathf.Lerp(0.35f, 1.45f, EaseOutQuad(u)) * PowerScale;
                    ImpactFlash.Transform.position = endPos;
                    ImpactFlash.Transform.localScale = Vector3.one * flashScale;
                    Color flashCol = Color.Lerp(whiteGold, vividOrange, u * 1.3f);
                    flashCol.a = 0.95f * flashFade;
                    ImpactFlash.Apply(block, flashCol, whiteGold, 2.0f, 2f);

                    ImpactHalo.Transform.position = endPos;
                    ImpactHalo.Transform.localScale = Vector3.one * (flashScale * 1.55f);
                    ImpactHalo.Apply(block, WithAlpha(deepFlame, 0.62f * burstFade), warmGold, 1.75f, 2f);

                    Vector3 groundImpact = Target + Vector3.up * 0.10f;
                    float ringRadius = Mathf.Lerp(0.28f, 2.45f, burstEase) * PowerScale;
                    ImpactGroundRing.Transform.position = groundImpact;
                    ImpactGroundRing.Transform.rotation = Quaternion.Euler(0f, u * 85f, 0f);
                    ImpactGroundRing.Transform.localScale = new Vector3(ringRadius, 1f, ringRadius);
                    ImpactGroundRing.Apply(block, WithAlpha(vividOrange, 0.88f * burstFade), warmGold, 1.60f, 1f);

                    ImpactGroundGlow.Transform.position = groundImpact + Vector3.up * 0.02f;
                    ImpactGroundGlow.Transform.rotation = Quaternion.Euler(0f, -u * 60f, 0f);
                    ImpactGroundGlow.Transform.localScale = new Vector3(ringRadius * 1.16f, 1f, ringRadius * 1.16f);
                    ImpactGroundGlow.Apply(block, WithAlpha(warmGold, 0.62f * burstFade), whiteGold, 1.75f, 1f);

                    float tiltRadius = Mathf.Lerp(0.25f, 2.05f, burstEase) * PowerScale;
                    ImpactTiltRing.Transform.position = endPos;
                    ImpactTiltRing.Transform.rotation = Quaternion.Euler(34f, 25f + u * 110f, 18f);
                    ImpactTiltRing.Transform.localScale = new Vector3(tiltRadius, 1f, tiltRadius);
                    ImpactTiltRing.Apply(block, WithAlpha(warmGold, 0.85f * burstFade), whiteGold, 1.75f, 0f);

                    // Radial anime flame spikes erupting in 3D hemisphere
                    for (int i = 0; i < BurstSpikes.Length; i++)
                    {
                        float az = i * (Mathf.PI * 2f / BurstSpikes.Length) + 0.35f * (i % 3);
                        float el = 0.12f + 0.82f * ((i * 5) % BurstSpikes.Length) / BurstSpikes.Length;
                        Vector3 d = new Vector3(Mathf.Cos(az) * Mathf.Cos(el), Mathf.Sin(el), Mathf.Sin(az) * Mathf.Cos(el)).normalized;

                        float reach = Mathf.Lerp(0.18f, 1.10f, burstEase) * PowerScale;
                        float len = Mathf.Lerp(0.45f, 1.45f, Mathf.Sin(u * Mathf.PI)) * PowerScale;
                        float w = Mathf.Lerp(0.38f, 0.09f, u) * PowerScale;

                        BurstSpikes[i].Transform.position = endPos + d * reach;
                        BurstSpikes[i].Transform.rotation = Quaternion.LookRotation(d, Vector3.up);
                        BurstSpikes[i].Transform.localScale = new Vector3(w, w, len);
                        Color sc = Color.Lerp(warmGold, deepFlame, (i % 3) * 0.42f + u * 0.4f);
                        sc.a = 0.90f * burstFade;
                        BurstSpikes[i].Apply(block, sc, whiteGold, 1.75f, 0f);
                    }

                    // Rising glowing ember sparks
                    for (int i = 0; i < BurstEmbers.Length; i++)
                    {
                        float az = i * 2.39996f + u * 2.4f;
                        float radial = (0.35f + 1.55f * ((i % 5) * 0.22f + 0.25f) * burstEase) * PowerScale;
                        float rise = (0.25f + 1.95f * u + (i % 4) * 0.25f * u) * PowerScale;
                        Vector3 ep = Target + new Vector3(Mathf.Cos(az) * radial, 0.35f + rise, Mathf.Sin(az) * radial);
                        float ms = Mathf.Lerp(0.17f, 0.05f, u) * PowerScale;
                        Color ec = Color.Lerp(whiteGold, vividOrange, u * 0.9f);
                        ec.a = 0.92f * (1f - SmoothStep(0.45f, 1.0f, u));
                        BurstEmbers[i].Transform.position = ep;
                        BurstEmbers[i].Transform.rotation = Quaternion.Euler(0f, az * 57.3f, 20f);
                        BurstEmbers[i].Transform.localScale = new Vector3(ms, ms * 1.9f, ms);
                        BurstEmbers[i].Apply(block, ec, whiteGold, 1.85f, 0f);
                    }
                }
                else
                {
                    ImpactFlash.SetVisible(false);
                    ImpactHalo.SetVisible(false);
                    ImpactGroundRing.SetVisible(false);
                    ImpactGroundGlow.SetVisible(false);
                    ImpactTiltRing.SetVisible(false);
                    for (int i = 0; i < BurstSpikes.Length; i++) BurstSpikes[i].SetVisible(false);
                    for (int i = 0; i < BurstEmbers.Length; i++) BurstEmbers[i].SetVisible(false);
                }
            }

            void EvaluateWind(float t, MaterialPropertyBlock block)
            {
                Vector3 flat = Target - Source;
                flat.y = 0f;
                float dist = flat.magnitude;
                Vector3 dir = dist > 0.01f ? flat / dist : Vector3.forward;
                float streamLen = Mathf.Max(3.4f, dist + 1.35f * PowerScale);
                Vector3 origin = Source + Vector3.up * 1.05f;
                Quaternion axisRot = Quaternion.LookRotation(dir, Vector3.up);

                Color turquoise = new Color(0.08f, 0.88f, 0.82f, 1f);
                Color aqua = new Color(0.32f, 0.96f, 1.00f, 1f);
                Color seafoam = new Color(0.86f, 1.00f, 1.00f, 1f);
                Color deepTeal = new Color(0.04f, 0.62f, 0.68f, 1f);

                // 5 swirling 3D helical turquoise ribbons
                for (int i = 0; i < WindRibbons.Length; i++)
                {
                    float stagger = i * 0.035f;
                    float u = Mathf.Clamp01((t - stagger) / 0.86f);
                    float env = SmoothStep(0.0f, 0.16f, u) * (1f - SmoothStep(0.66f, 1.0f, u));
                    if (env <= 0.005f)
                    {
                        WindRibbons[i].SetVisible(false);
                        continue;
                    }

                    float baseAngle = i * (360f / WindRibbons.Length);
                    float spin = baseAngle + t * (480f + (i % 2) * 140f);
                    float reach = Mathf.Lerp(0.28f, 1.05f, EaseOutCubic(u)) * streamLen;
                    float slide = Mathf.Lerp(-0.15f, 0.65f, u) * PowerScale;
                    float radialScale = (0.85f + 0.18f * (i % 3)) * PowerScale;

                    WindRibbons[i].Transform.position = origin + dir * slide;
                    WindRibbons[i].Transform.rotation = axisRot * Quaternion.Euler(0f, 0f, spin);
                    WindRibbons[i].Transform.localScale = new Vector3(radialScale, radialScale, reach);

                    Color rc = (i & 1) == 0 ? turquoise : aqua;
                    rc.a = ((i & 1) == 0 ? 0.88f : 0.72f) * env;
                    WindRibbons[i].Apply(block, rc, seafoam, (i & 1) == 0 ? 1.50f : 1.70f, 1f);
                }

                // 3 forward surging anime air-pressure crescent blades
                for (int i = 0; i < WindCrescents.Length; i++)
                {
                    float start = 0.09f + i * 0.14f;
                    float dur = 0.56f;
                    float u = (t - start) / dur;
                    if (u <= 0f || u >= 1f)
                    {
                        WindCrescents[i].SetVisible(false);
                        continue;
                    }
                    float eased = EaseOutQuad(u);
                    float fade = SmoothStep(0f, 0.18f, u) * (1f - SmoothStep(0.60f, 1f, u));
                    float travel = Mathf.Lerp(0.45f, streamLen * 0.96f, eased);
                    float width = Mathf.Lerp(0.65f, 1.85f, eased) * PowerScale;
                    float bank = (i - 1) * 26f + Mathf.Sin(u * Mathf.PI) * 18f;

                    WindCrescents[i].Transform.position = origin + dir * travel + Vector3.up * ((i - 1) * 0.18f);
                    WindCrescents[i].Transform.rotation = axisRot * Quaternion.Euler(14f, 0f, bank);
                    WindCrescents[i].Transform.localScale = new Vector3(width, width * 0.9f, width * 0.85f);

                    Color cc = i == 1 ? aqua : turquoise;
                    cc.a = 0.86f * fade;
                    WindCrescents[i].Apply(block, cc, seafoam, 1.65f, 1f);
                }

                // 14 elongated turquoise air-wisp motes spiraling down the gale corridor
                Vector3 right = Vector3.Cross(Vector3.up, dir).normalized;
                if (right.sqrMagnitude < 0.01f) right = Vector3.right;
                Vector3 up = Vector3.Cross(dir, right);

                for (int i = 0; i < WindWisps.Length; i++)
                {
                    float phase = (i / (float)WindWisps.Length) * 0.35f;
                    float u = (t - phase) / 0.72f;
                    if (u <= 0f || u >= 1f)
                    {
                        WindWisps[i].SetVisible(false);
                        continue;
                    }
                    float fade = SmoothStep(0f, 0.15f, u) * (1f - SmoothStep(0.68f, 1f, u));
                    float z = Mathf.Lerp(0.25f, streamLen * 1.04f, EaseOutQuad(u));
                    float ang = i * 1.75f + u * 9.5f;
                    float r = Mathf.Lerp(0.24f, 1.05f, u) * PowerScale;
                    Vector3 wp = origin + dir * z + (right * Mathf.Cos(ang) + up * Mathf.Sin(ang)) * r;

                    float s = (0.10f + 0.04f * (i % 3)) * PowerScale;
                    WindWisps[i].Transform.position = wp;
                    WindWisps[i].Transform.rotation = axisRot * Quaternion.Euler(90f, 0f, ang * 57.3f);
                    WindWisps[i].Transform.localScale = new Vector3(s, s * 4.2f, s);

                    Color wc = (i & 1) == 0 ? seafoam : Color.Lerp(turquoise, deepTeal, 0.3f);
                    wc.a = 0.88f * fade;
                    WindWisps[i].Apply(block, wc, seafoam, 1.70f, 0f);
                }

                // Target gust vortex ring showing push impact
                if (t >= 0.34f && t <= 0.96f)
                {
                    float u = (t - 0.34f) / 0.62f;
                    float fade = SmoothStep(0f, 0.16f, u) * (1f - SmoothStep(0.55f, 1f, u));
                    float r = Mathf.Lerp(0.35f, 1.95f, EaseOutCubic(u)) * PowerScale;
                    Vector3 gp = Target + Vector3.up * 0.12f;

                    WindTargetRing.Transform.position = gp;
                    WindTargetRing.Transform.rotation = Quaternion.Euler(0f, u * 260f, 0f);
                    WindTargetRing.Transform.localScale = new Vector3(r, 1f, r);
                    WindTargetRing.Apply(block, WithAlpha(turquoise, 0.82f * fade), seafoam, 1.55f, 1f);

                    WindTargetGlow.Transform.position = gp + Vector3.up * (0.28f + 0.55f * u);
                    WindTargetGlow.Transform.rotation = Quaternion.Euler(0f, -u * 320f, 0f);
                    WindTargetGlow.Transform.localScale = new Vector3(r * 0.82f, 1f, r * 0.82f);
                    WindTargetGlow.Apply(block, WithAlpha(aqua, 0.78f * fade), seafoam, 1.70f, 0f);
                }
                else
                {
                    WindTargetRing.SetVisible(false);
                    WindTargetGlow.SetVisible(false);
                }
            }

            void EvaluateHeal(float t, MaterialPropertyBlock block)
            {
                Color gold = new Color(1.00f, 0.82f, 0.24f, 1f);
                Color brightGold = new Color(1.00f, 0.97f, 0.78f, 1f);
                Color emerald = new Color(0.18f, 0.95f, 0.48f, 1f);
                Color mint = new Color(0.68f, 1.00f, 0.80f, 1f);

                float sigilAlpha = SmoothStep(0f, 0.12f, t) * (1f - SmoothStep(0.76f, 1f, t));
                float sigilScale = 1.38f * PowerScale * EaseOutBack(Mathf.Clamp01(t / 0.16f));

                // Gold lotus healing sigil on the ground circle
                HealLotusSigil.Transform.localPosition = Vector3.up * 0.03f;
                HealLotusSigil.Transform.localRotation = Quaternion.Euler(0f, -t * 44f, 0f);
                HealLotusSigil.Transform.localScale = new Vector3(sigilScale, 1f, sigilScale);
                HealLotusSigil.Apply(block, WithAlpha(gold, 0.96f * sigilAlpha), brightGold, 1.65f, 0f);

                HealLotusGlow.Transform.localPosition = Vector3.up * 0.05f;
                HealLotusGlow.Transform.localRotation = Quaternion.Euler(0f, t * 32f, 0f);
                HealLotusGlow.Transform.localScale = new Vector3(sigilScale * 1.08f, 1f, sigilScale * 1.08f);
                HealLotusGlow.Apply(block, WithAlpha(brightGold, 0.58f * sigilAlpha), brightGold, 1.75f, 0f);

                // Rising golden sanctuary halo ascending around the hero
                float riseU = Mathf.Clamp01((t - 0.08f) / 0.76f);
                float riseAlpha = SmoothStep(0f, 0.16f, riseU) * (1f - SmoothStep(0.68f, 1f, riseU));
                float riseY = Mathf.Lerp(0.16f, 2.25f, EaseOutQuad(riseU));
                float riseR = Mathf.Lerp(0.95f, 1.35f, riseU) * PowerScale;

                HealRisingRing.Transform.position = Source + Vector3.up * riseY;
                HealRisingRing.Transform.rotation = Quaternion.Euler(0f, t * 140f, 0f);
                HealRisingRing.Transform.localScale = new Vector3(riseR, 1f, riseR);
                HealRisingRing.Apply(block, WithAlpha(gold, 0.92f * riseAlpha), brightGold, 1.65f, 0f);

                HealRisingGlow.Transform.position = Source + Vector3.up * (riseY - 0.02f);
                HealRisingGlow.Transform.rotation = Quaternion.Euler(0f, -t * 110f, 0f);
                HealRisingGlow.Transform.localScale = new Vector3(riseR * 1.15f, 1f, riseR * 1.15f);
                HealRisingGlow.Apply(block, WithAlpha(emerald, 0.55f * riseAlpha), mint, 1.60f, 1f);

                // Floating overhead gold healing crest
                float crestU = Mathf.Clamp01((t - 0.18f) / 0.74f);
                float crestAlpha = SmoothStep(0f, 0.22f, crestU) * (1f - SmoothStep(0.68f, 1f, crestU));
                float crestScale = Mathf.Lerp(0.32f, 0.78f, EaseOutCubic(crestU)) * PowerScale;
                HealCrest.Transform.position = Source + Vector3.up * (2.25f + 0.22f * crestU);
                HealCrest.Transform.rotation = Quaternion.Euler(0f, t * 90f, 0f);
                HealCrest.Transform.localScale = new Vector3(crestScale, 1f, crestScale);
                HealCrest.Apply(block, WithAlpha(gold, 0.85f * crestAlpha), brightGold, 1.85f, 0f);

                // Translucent sanctuary light pillar
                float pillarAlpha = SmoothStep(0.06f, 0.24f, t) * (1f - SmoothStep(0.64f, 0.94f, t));
                HealPillar.Transform.position = Source + Vector3.up * 0.10f;
                HealPillar.Transform.rotation = Quaternion.Euler(0f, -t * 50f, 0f);
                HealPillar.Transform.localScale = new Vector3(0.92f * PowerScale, 2.35f * PowerScale, 0.92f * PowerScale);
                HealPillar.Apply(block, WithAlpha(emerald, 0.34f * pillarAlpha), brightGold, 1.45f, 1f);

                // Mid-cast vitality pulse ring at chest height
                if (t >= 0.30f && t <= 0.88f)
                {
                    float pu = (t - 0.30f) / 0.58f;
                    float pf = SmoothStep(0f, 0.16f, pu) * (1f - SmoothStep(0.55f, 1f, pu));
                    float pr = Mathf.Lerp(0.45f, 2.15f, EaseOutCubic(pu)) * PowerScale;
                    HealPulseRing.Transform.position = Source + Vector3.up * 1.08f;
                    HealPulseRing.Transform.rotation = Quaternion.Euler(0f, pu * 95f, 0f);
                    HealPulseRing.Transform.localScale = new Vector3(pr, 1f, pr);
                    HealPulseRing.Apply(block, WithAlpha(Color.Lerp(gold, emerald, pu), 0.72f * pf), brightGold, 1.65f, 1f);
                }
                else
                {
                    HealPulseRing.SetVisible(false);
                }

                // 22 luminous emerald & mint green rising motes
                for (int i = 0; i < HealMotes.Length; i++)
                {
                    float frac = i / (float)HealMotes.Length;
                    float start = frac * 0.42f;
                    float life = 0.58f;
                    float u = (t - start) / life;
                    if (u <= 0f || u >= 1f)
                    {
                        HealMotes[i].SetVisible(false);
                        continue;
                    }

                    float fade = SmoothStep(0f, 0.16f, u) * (1f - SmoothStep(0.66f, 1f, u));
                    float baseAz = i * 2.39996f;
                    float az = baseAz + u * (2.6f + (i % 3) * 0.65f);
                    float r = (0.36f + 0.78f * ((i * 7) % 11) / 10f) * PowerScale * (1f - 0.18f * u);
                    float y = Mathf.Lerp(0.14f, 2.75f * PowerScale, EaseOutQuad(u));

                    float s = (0.11f + 0.055f * (i % 3)) * PowerScale * (0.75f + 0.35f * Mathf.Sin(u * Mathf.PI));
                    HealMotes[i].Transform.position = Source + new Vector3(Mathf.Cos(az) * r, y, Mathf.Sin(az) * r);
                    HealMotes[i].Transform.rotation = Quaternion.Euler(0f, az * 57.3f, 0f);
                    HealMotes[i].Transform.localScale = new Vector3(s, s * 1.95f, s);

                    bool isGoldAccent = (i % 6) == 0;
                    Color mc = isGoldAccent ? brightGold : Color.Lerp(emerald, mint, (i % 4) * 0.28f);
                    mc.a = 0.94f * fade;
                    HealMotes[i].Apply(block, mc, isGoldAccent ? brightGold : mint, 1.80f, 0f);
                }
            }

            static Vector3 SampleArc(Vector3 a, Vector3 b, float height, float u)
            {
                Vector3 p = Vector3.Lerp(a, b, u);
                p.y += Mathf.Sin(u * Mathf.PI) * height;
                return p;
            }

            static Color WithAlpha(Color c, float a) => new Color(c.r, c.g, c.b, Mathf.Clamp01(a));
            static float EaseOutQuad(float x) => 1f - (1f - x) * (1f - x);
            static float EaseOutCubic(float x) { float k = 1f - x; return 1f - k * k * k; }
            static float EaseOutBack(float x)
            {
                const float c1 = 1.70158f;
                const float c3 = c1 + 1f;
                float k = x - 1f;
                return 1f + c3 * k * k * k + c1 * k * k;
            }
            static float SmoothStep(float a, float b, float x)
            {
                float t = Mathf.Clamp01((x - a) / (b - a));
                return t * t * (3f - 2f * t);
            }
        }

        // ------------------------------------------------------------------
        // Procedural 3D Mesh Builders (no external assets or particle module)
        // ------------------------------------------------------------------

        static Mesh BuildAnnulusMesh(float innerR, float outerR, int segments)
        {
            var verts = new Vector3[(segments + 1) * 2];
            var norms = new Vector3[verts.Length];
            var uvs = new Vector2[verts.Length];
            var cols = new Color[verts.Length];
            var tris = new int[segments * 6];

            for (int i = 0; i <= segments; i++)
            {
                float a = (i / (float)segments) * Mathf.PI * 2f;
                float c = Mathf.Cos(a);
                float s = Mathf.Sin(a);
                int v = i * 2;
                verts[v] = new Vector3(c * innerR, 0f, s * innerR);
                verts[v + 1] = new Vector3(c * outerR, 0f, s * outerR);
                norms[v] = Vector3.up;
                norms[v + 1] = Vector3.up;
                // uv.x = 0.5 avoids open-ribbon end fade on closed rings
                uvs[v] = new Vector2(0.5f, 0f);
                uvs[v + 1] = new Vector2(0.5f, 1f);
                cols[v] = Color.white;
                cols[v + 1] = Color.white;

                if (i < segments)
                {
                    int t = i * 6;
                    tris[t] = v;
                    tris[t + 1] = v + 1;
                    tris[t + 2] = v + 2;
                    tris[t + 3] = v + 2;
                    tris[t + 4] = v + 1;
                    tris[t + 5] = v + 3;
                }
            }

            return FinalizeMesh("SpellFx_Annulus", verts, norms, uvs, cols, tris);
        }

        static Mesh BuildPolygonStarMesh(int sides, int copies, float radius, float halfWidth)
        {
            var verts = new List<Vector3>();
            var norms = new List<Vector3>();
            var uvs = new List<Vector2>();
            var cols = new List<Color>();
            var tris = new List<int>();

            float step = Mathf.PI * 2f / sides;
            for (int c = 0; c < copies; c++)
            {
                float offset = c * (step * 0.5f);
                for (int i = 0; i < sides; i++)
                {
                    float a0 = offset + i * step;
                    float a1 = offset + (i + 1) * step;
                    Vector3 p0 = new Vector3(Mathf.Cos(a0) * radius, 0f, Mathf.Sin(a0) * radius);
                    Vector3 p1 = new Vector3(Mathf.Cos(a1) * radius, 0f, Mathf.Sin(a1) * radius);
                    AddFlatBar(verts, norms, uvs, cols, tris, p0, p1, halfWidth);
                }
            }

            return FinalizeMesh("SpellFx_Star", verts.ToArray(), norms.ToArray(), uvs.ToArray(), cols.ToArray(), tris.ToArray());
        }

        static Mesh BuildLotusSigilMesh(int petals, float radius, float halfWidth)
        {
            var verts = new List<Vector3>();
            var norms = new List<Vector3>();
            var uvs = new List<Vector2>();
            var cols = new List<Color>();
            var tris = new List<int>();

            const int arcSteps = 10;
            for (int p = 0; p < petals; p++)
            {
                float baseAng = p * (Mathf.PI * 2f / petals);
                Vector3 fwd = new Vector3(Mathf.Cos(baseAng), 0f, Mathf.Sin(baseAng));
                Vector3 side = new Vector3(-fwd.z, 0f, fwd.x);

                for (int s = -1; s <= 1; s += 2)
                {
                    Vector3 prev = fwd * (radius * 0.16f);
                    for (int k = 1; k <= arcSteps; k++)
                    {
                        float u = k / (float)arcSteps;
                        float along = Mathf.Lerp(radius * 0.16f, radius, u);
                        float bulge = Mathf.Sin(u * Mathf.PI) * radius * 0.28f * s;
                        Vector3 curr = fwd * along + side * bulge;
                        AddFlatBar(verts, norms, uvs, cols, tris, prev, curr, halfWidth * (0.65f + 0.35f * Mathf.Sin(u * Mathf.PI)));
                        prev = curr;
                    }
                }
            }

            // Inner sacred cross-diamond
            float inner = radius * 0.34f;
            AddFlatBar(verts, norms, uvs, cols, tris, new Vector3(-inner, 0f, 0f), new Vector3(inner, 0f, 0f), halfWidth * 0.9f);
            AddFlatBar(verts, norms, uvs, cols, tris, new Vector3(0f, 0f, -inner), new Vector3(0f, 0f, inner), halfWidth * 0.9f);

            return FinalizeMesh("SpellFx_LotusSigil", verts.ToArray(), norms.ToArray(), uvs.ToArray(), cols.ToArray(), tris.ToArray());
        }

        static Mesh BuildRuneRingMesh(int count, float innerR, float outerR, float strokeHalfW)
        {
            var verts = new List<Vector3>();
            var norms = new List<Vector3>();
            var uvs = new List<Vector2>();
            var cols = new List<Color>();
            var tris = new List<int>();

            float midR = (innerR + outerR) * 0.5f;
            float radialH = (outerR - innerR) * 0.48f;
            float tangW = radialH * 0.78f;

            for (int i = 0; i < count; i++)
            {
                float ang = i * (Mathf.PI * 2f / count);
                Vector3 rad = new Vector3(Mathf.Cos(ang), 0f, Mathf.Sin(ang));
                Vector3 tan = new Vector3(-rad.z, 0f, rad.x);
                Vector3 center = rad * midR;

                Vector3 Pt(float tx, float ry) => center + tan * (tx * tangW) + rad * (ry * radialH);

                // 4 distinct arcane runic glyph patterns cycled around the ring
                int glyph = i % 4;
                if (glyph == 0)
                {
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(0f, -1f), Pt(0f, 1f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(0f, 0.85f), Pt(0.85f, 0.1f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(0f, 0.15f), Pt(-0.85f, -0.55f), strokeHalfW);
                }
                else if (glyph == 1)
                {
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(-0.75f, -0.9f), Pt(0f, 1f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(0.75f, -0.9f), Pt(0f, 1f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(-0.55f, -0.1f), Pt(0.55f, -0.1f), strokeHalfW);
                }
                else if (glyph == 2)
                {
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(-0.75f, -0.9f), Pt(0.75f, 0.9f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(-0.75f, 0.9f), Pt(0.75f, -0.9f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(-0.6f, 0.9f), Pt(0.6f, 0.9f), strokeHalfW);
                }
                else
                {
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(0f, 1f), Pt(0.8f, 0f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(0.8f, 0f), Pt(0f, -1f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(0f, -1f), Pt(-0.8f, 0f), strokeHalfW);
                    AddFlatBar(verts, norms, uvs, cols, tris, Pt(-0.8f, 0f), Pt(0f, 1f), strokeHalfW);
                }
            }

            return FinalizeMesh("SpellFx_RuneRing", verts.ToArray(), norms.ToArray(), uvs.ToArray(), cols.ToArray(), tris.ToArray());
        }

        static void AddFlatBar(List<Vector3> verts, List<Vector3> norms, List<Vector2> uvs, List<Color> cols, List<int> tris,
            Vector3 a, Vector3 b, float halfWidth)
        {
            Vector3 d = b - a;
            if (d.sqrMagnitude < 0.000001f) return;
            d.Normalize();
            Vector3 side = new Vector3(-d.z, 0f, d.x) * halfWidth;

            int v = verts.Count;
            verts.Add(a - side);
            verts.Add(a + side);
            verts.Add(b - side);
            verts.Add(b + side);
            for (int i = 0; i < 4; i++)
            {
                norms.Add(Vector3.up);
                cols.Add(Color.white);
            }
            uvs.Add(new Vector2(0.5f, 0f));
            uvs.Add(new Vector2(0.5f, 1f));
            uvs.Add(new Vector2(0.5f, 0f));
            uvs.Add(new Vector2(0.5f, 1f));

            tris.Add(v); tris.Add(v + 1); tris.Add(v + 2);
            tris.Add(v + 2); tris.Add(v + 1); tris.Add(v + 3);
        }

        static Mesh BuildCylinderAuraMesh(float radius, float height, int segments)
        {
            var verts = new Vector3[(segments + 1) * 2];
            var norms = new Vector3[verts.Length];
            var uvs = new Vector2[verts.Length];
            var cols = new Color[verts.Length];
            var tris = new int[segments * 6];

            for (int i = 0; i <= segments; i++)
            {
                float a = (i / (float)segments) * Mathf.PI * 2f;
                float c = Mathf.Cos(a);
                float s = Mathf.Sin(a);
                int v = i * 2;
                verts[v] = new Vector3(c * radius, 0f, s * radius);
                verts[v + 1] = new Vector3(c * radius * 1.04f, height, s * radius * 1.04f);
                norms[v] = new Vector3(c, 0f, s);
                norms[v + 1] = new Vector3(c, 0f, s);
                uvs[v] = new Vector2(0.5f, 0f);
                uvs[v + 1] = new Vector2(0.5f, 1f);
                cols[v] = Color.white;
                cols[v + 1] = new Color(1f, 1f, 1f, 0.2f);

                if (i < segments)
                {
                    int t = i * 6;
                    tris[t] = v;
                    tris[t + 1] = v + 1;
                    tris[t + 2] = v + 2;
                    tris[t + 3] = v + 2;
                    tris[t + 4] = v + 1;
                    tris[t + 5] = v + 3;
                }
            }

            return FinalizeMesh("SpellFx_CylinderAura", verts, norms, uvs, cols, tris);
        }

        static Mesh BuildSphereMesh(int lonSegs, int latSegs)
        {
            var verts = new Vector3[(lonSegs + 1) * (latSegs + 1)];
            var norms = new Vector3[verts.Length];
            var uvs = new Vector2[verts.Length];
            var cols = new Color[verts.Length];
            var tris = new int[lonSegs * latSegs * 6];

            int idx = 0;
            for (int y = 0; y <= latSegs; y++)
            {
                float v = y / (float)latSegs;
                float phi = v * Mathf.PI;
                float sp = Mathf.Sin(phi);
                float cp = Mathf.Cos(phi);
                for (int x = 0; x <= lonSegs; x++)
                {
                    float u = x / (float)lonSegs;
                    float theta = u * Mathf.PI * 2f;
                    Vector3 n = new Vector3(sp * Mathf.Cos(theta), cp, sp * Mathf.Sin(theta));
                    verts[idx] = n;
                    norms[idx] = n;
                    uvs[idx] = new Vector2(u, v);
                    cols[idx] = Color.white;
                    idx++;
                }
            }

            int t = 0;
            int stride = lonSegs + 1;
            for (int y = 0; y < latSegs; y++)
            {
                for (int x = 0; x < lonSegs; x++)
                {
                    int a = y * stride + x;
                    int b = a + 1;
                    int c = a + stride;
                    int d = c + 1;
                    tris[t++] = a; tris[t++] = b; tris[t++] = c;
                    tris[t++] = c; tris[t++] = b; tris[t++] = d;
                }
            }

            return FinalizeMesh("SpellFx_Orb", verts, norms, uvs, cols, tris);
        }

        static Mesh BuildDiamondMoteMesh(float radius, float halfHeight)
        {
            var verts = new[]
            {
                new Vector3(0f, halfHeight, 0f),
                new Vector3(radius, 0f, 0f),
                new Vector3(0f, 0f, radius),
                new Vector3(-radius, 0f, 0f),
                new Vector3(0f, 0f, -radius),
                new Vector3(0f, -halfHeight, 0f)
            };
            var norms = new Vector3[verts.Length];
            var uvs = new Vector2[verts.Length];
            var cols = new Color[verts.Length];
            for (int i = 0; i < verts.Length; i++)
            {
                norms[i] = verts[i].normalized;
                uvs[i] = new Vector2(0.5f, i == 0 || i == 5 ? 0.5f : 0.25f);
                cols[i] = Color.white;
            }
            var tris = new[]
            {
                0, 2, 1,  0, 3, 2,  0, 4, 3,  0, 1, 4,
                5, 1, 2,  5, 2, 3,  5, 3, 4,  5, 4, 1
            };
            return FinalizeMesh("SpellFx_Mote", verts, norms, uvs, cols, tris);
        }

        static Mesh BuildSpikeMesh(float baseRadius, float length)
        {
            // Pointed 4-sided energy shard along +Z with luminous core at base
            var verts = new[]
            {
                new Vector3(0f, 0f, length),
                new Vector3(baseRadius, 0f, 0.14f * length),
                new Vector3(0f, baseRadius, 0.14f * length),
                new Vector3(-baseRadius, 0f, 0.14f * length),
                new Vector3(0f, -baseRadius, 0.14f * length),
                new Vector3(0f, 0f, 0f)
            };
            var norms = new Vector3[verts.Length];
            var uvs = new[]
            {
                new Vector2(0.95f, 0.5f),
                new Vector2(0.25f, 0.15f),
                new Vector2(0.25f, 0.85f),
                new Vector2(0.25f, 0.15f),
                new Vector2(0.25f, 0.85f),
                new Vector2(0.05f, 0.5f)
            };
            var cols = new[]
            {
                new Color(1f, 1f, 1f, 0.15f),
                Color.white,
                Color.white,
                Color.white,
                Color.white,
                Color.white
            };
            for (int i = 0; i < verts.Length; i++)
                norms[i] = (verts[i] - new Vector3(0f, 0f, 0.14f * length)).normalized;
            var tris = new[]
            {
                0, 1, 2,  0, 2, 3,  0, 3, 4,  0, 4, 1,
                5, 2, 1,  5, 3, 2,  5, 4, 3,  5, 1, 4
            };
            return FinalizeMesh("SpellFx_Spike", verts, norms, uvs, cols, tris);
        }

        static Mesh BuildCrescentMesh(float arcDegrees, float radius, float thickness, int segments)
        {
            var verts = new Vector3[(segments + 1) * 2];
            var norms = new Vector3[verts.Length];
            var uvs = new Vector2[verts.Length];
            var cols = new Color[verts.Length];
            var tris = new int[segments * 6];

            float halfRad = arcDegrees * 0.5f * Mathf.Deg2Rad;
            for (int i = 0; i <= segments; i++)
            {
                float u = i / (float)segments;
                float a = Mathf.Lerp(-halfRad, halfRad, u);
                float taper = Mathf.Sin(u * Mathf.PI);
                float rOuter = radius;
                float rInner = radius - thickness * taper;
                float x = Mathf.Sin(a);
                float z = Mathf.Cos(a);

                int v = i * 2;
                verts[v] = new Vector3(x * rInner, -0.05f * taper, (z - 1f) * radius * 0.65f);
                verts[v + 1] = new Vector3(x * rOuter, 0.08f * taper, (z - 1f) * radius * 0.65f + thickness * 0.45f * taper);
                norms[v] = Vector3.up;
                norms[v + 1] = Vector3.up;
                uvs[v] = new Vector2(u, 0f);
                uvs[v + 1] = new Vector2(u, 1f);
                cols[v] = new Color(1f, 1f, 1f, 0.65f);
                cols[v + 1] = Color.white;

                if (i < segments)
                {
                    int t = i * 6;
                    tris[t] = v; tris[t + 1] = v + 1; tris[t + 2] = v + 2;
                    tris[t + 3] = v + 2; tris[t + 4] = v + 1; tris[t + 5] = v + 3;
                }
            }

            return FinalizeMesh("SpellFx_Crescent", verts, norms, uvs, cols, tris);
        }

        static Mesh BuildHelicalRibbonMesh(int segments, float turns, float startR, float endR, float halfWidth, float phase)
        {
            // Crossed 2-strip helical ribbon so it reads clearly from both perspective (7 deg) and tactical (43 deg)
            int stripVerts = (segments + 1) * 2;
            var verts = new Vector3[stripVerts * 2];
            var norms = new Vector3[verts.Length];
            var uvs = new Vector2[verts.Length];
            var cols = new Color[verts.Length];
            var tris = new int[segments * 6 * 2];

            for (int strip = 0; strip < 2; strip++)
            {
                int vBase = strip * stripVerts;
                int tBase = strip * segments * 6;

                for (int i = 0; i <= segments; i++)
                {
                    float u = i / (float)segments;
                    float ang = phase + u * turns * Mathf.PI * 2f;
                    float r = Mathf.Lerp(startR, endR, u);
                    float w = halfWidth * Mathf.Sin(u * Mathf.PI);

                    Vector3 center = new Vector3(Mathf.Cos(ang) * r, Mathf.Sin(ang) * r, u);
                    Vector3 radial = new Vector3(Mathf.Cos(ang), Mathf.Sin(ang), 0f);
                    Vector3 binormal = new Vector3(-Mathf.Sin(ang), Mathf.Cos(ang), 0f);
                    Vector3 offset = (strip == 0 ? radial : binormal * 0.85f) * w;
                    Vector3 normal = strip == 0 ? binormal : radial;

                    int v = vBase + i * 2;
                    verts[v] = center - offset;
                    verts[v + 1] = center + offset;
                    norms[v] = normal;
                    norms[v + 1] = normal;
                    uvs[v] = new Vector2(u, 0f);
                    uvs[v + 1] = new Vector2(u, 1f);
                    cols[v] = Color.white;
                    cols[v + 1] = Color.white;

                    if (i < segments)
                    {
                        int t = tBase + i * 6;
                        tris[t] = v; tris[t + 1] = v + 1; tris[t + 2] = v + 2;
                        tris[t + 3] = v + 2; tris[t + 4] = v + 1; tris[t + 5] = v + 3;
                    }
                }
            }

            return FinalizeMesh("SpellFx_HelicalRibbon", verts, norms, uvs, cols, tris);
        }

        static Mesh FinalizeMesh(string name, Vector3[] verts, Vector3[] norms, Vector2[] uvs, Color[] cols, int[] tris)
        {
            var mesh = new Mesh { name = name };
            mesh.vertices = verts;
            mesh.normals = norms;
            mesh.uv = uvs;
            mesh.colors = cols;
            mesh.triangles = tris;
            mesh.RecalculateBounds();
            return mesh;
        }
    }
}
