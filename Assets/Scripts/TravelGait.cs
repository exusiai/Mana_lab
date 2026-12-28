using System.Collections.Generic;
using UnityEngine;

public partial class Frontier
{
    public float GaitDisplacement { get; private set; }

    const byte GaitRigid = 0, GaitLegL = 1, GaitLegR = 2, GaitArmL = 3, GaitArmR = 4, GaitCloak = 5, GaitSkirt = 6, GaitPack = 7;

    Mesh gaitMesh;
    Vector3[] gaitBase;
    Vector3[] gaitWork;
    byte[] gaitPart;
    float[] gaitW0, gaitW1, gaitW2;
    float gaitPhase, gaitBlend;
    bool gaitRestored = true;

    void InitGait()
    {
        GaitDisplacement = 0f;
        gaitPhase = 0f;
        gaitBlend = 0f;
        gaitRestored = true;
        if (!hero || gaitMesh) return;

        var mf = hero.GetComponentInChildren<MeshFilter>();
        if (!mf || !mf.sharedMesh) return;

        var clone = Instantiate(mf.sharedMesh);
        clone.name = mf.sharedMesh.name + "_Gait";
        var verts = clone.vertices;
        if (verts == null || verts.Length == 0)
        {
            Destroy(clone);
            return;
        }

        clone.MarkDynamic();
        mf.sharedMesh = clone;
        gaitMesh = clone;
        gaitBase = verts;
        gaitWork = new Vector3[verts.Length];
        System.Array.Copy(verts, gaitWork, verts.Length);

        ClassifyGaitVertices(clone.triangles);
    }

    void ClassifyGaitVertices(int[] tris)
    {
        int n = gaitBase.Length;
        var parent = new int[n];
        for (int i = 0; i < n; i++) parent[i] = i;

        // Weld vertices split by hard normals/submesh seams (0.2mm grid) without merging separate parts.
        var posMap = new Dictionary<long, int>(n);
        for (int i = 0; i < n; i++)
        {
            var v = gaitBase[i];
            long key = ((long)(Mathf.RoundToInt(v.x * 5000f) + 1048576) << 42)
                     | ((long)(Mathf.RoundToInt(v.y * 5000f) + 1048576) << 21)
                     | (long)(Mathf.RoundToInt(v.z * 5000f) + 1048576);
            if (posMap.TryGetValue(key, out int first)) GaitUnion(parent, first, i);
            else posMap[key] = i;
        }

        if (tris != null)
        {
            for (int t = 0; t + 2 < tris.Length; t += 3)
            {
                GaitUnion(parent, tris[t], tris[t + 1]);
                GaitUnion(parent, tris[t], tris[t + 2]);
            }
        }

        var bounds = new Dictionary<int, Bounds>(128);
        for (int i = 0; i < n; i++)
        {
            int r = GaitFind(parent, i);
            if (bounds.TryGetValue(r, out var b))
            {
                b.Encapsulate(gaitBase[i]);
                bounds[r] = b;
            }
            else bounds[r] = new Bounds(gaitBase[i], Vector3.zero);
        }

        var compPart = new Dictionary<int, byte>(bounds.Count);
        foreach (var kv in bounds)
        {
            var mn = kv.Value.min;
            var mx = kv.Value.max;
            float maxAbsX = Mathf.Max(Mathf.Abs(mn.x), Mathf.Abs(mx.x));
            byte part = GaitRigid;

            if (mx.y <= 1.03f && maxAbsX <= 0.145f && mn.z >= -0.04f && (mn.x > -0.01f || mx.x < 0.01f))
                part = (mn.x + mx.x) < 0f ? GaitLegL : GaitLegR;
            else if ((mn.x > 0.07f || mx.x < -0.07f) && mn.y >= 0.81f && mx.y <= 1.43f && mn.z >= -0.01f && mx.z <= 0.170f && maxAbsX >= 0.185f)
                part = (mn.x + mx.x) < 0f ? GaitArmL : GaitArmR;
            else if (mn.x < -0.20f && mx.x > 0.20f && mn.y >= 0.35f && mn.y <= 0.55f && mx.y >= 1.30f && mx.y <= 1.45f && mn.z < -0.15f)
                part = GaitCloak;
            else if (mn.x < -0.14f && mx.x > 0.14f && mn.y >= 0.65f && mn.y <= 0.80f && mx.y >= 1.05f && mx.y <= 1.18f)
                part = GaitSkirt;
            else if (mx.z <= -0.085f && mn.y >= 1.00f && mx.y <= 1.45f)
                part = GaitPack;

            compPart[kv.Key] = part;
        }

        gaitPart = new byte[n];
        gaitW0 = new float[n];
        gaitW1 = new float[n];
        gaitW2 = new float[n];

        for (int i = 0; i < n; i++)
        {
            byte p = compPart[GaitFind(parent, i)];
            gaitPart[i] = p;
            var v = gaitBase[i];
            if (p == GaitLegL || p == GaitLegR)
            {
                gaitW0[i] = GaitSmooth01((1.01f - v.y) / 0.14f);
                gaitW1[i] = GaitSmooth01((0.62f - v.y) / 0.14f);
                gaitW2[i] = GaitSmooth01((0.12f - v.y) / 0.06f);
            }
            else if (p == GaitArmL || p == GaitArmR)
            {
                gaitW0[i] = GaitSmooth01((1.40f - v.y) / 0.08f);
                gaitW1[i] = GaitSmooth01((1.21f - v.y) / 0.09f);
            }
            else if (p == GaitCloak)
            {
                float t = GaitSmooth01((1.36f - v.y) / 0.93f);
                gaitW0[i] = t * t;
                gaitW1[i] = Mathf.Clamp(v.x / 0.16f, -1f, 1f);
            }
            else if (p == GaitSkirt)
            {
                float t = GaitSmooth01((1.06f - v.y) / 0.34f);
                gaitW0[i] = t * t;
                gaitW1[i] = Mathf.Clamp(v.x / 0.08f, -1f, 1f);
            }
        }
    }

    void StepGait(float meters, float dt)
    {
        if (!gaitMesh || gaitBase == null) return;

        float safeDt = dt > 0f ? dt : 0f;
        if (meters > 1e-5f)
        {
            gaitPhase = (gaitPhase + meters * (2f * Mathf.PI / 1.46f)) % (2f * Mathf.PI);
            float speed = safeDt > 1e-5f ? meters / safeDt : 5f;
            float target = Mathf.Clamp01(speed / 3.5f);
            float k = safeDt > 1e-5f ? 1f - Mathf.Exp(-14f * safeDt) : 1f;
            gaitBlend = Mathf.Lerp(gaitBlend, target, k);
        }
        else
        {
            float k = safeDt > 1e-5f ? 1f - Mathf.Exp(-10f * safeDt) : 1f;
            gaitBlend = Mathf.Lerp(gaitBlend, 0f, k);
        }

        if (gaitBlend < 0.0005f)
        {
            gaitBlend = 0f;
            GaitDisplacement = 0f;
            if (!gaitRestored)
            {
                System.Array.Copy(gaitBase, gaitWork, gaitBase.Length);
                gaitMesh.vertices = gaitWork;
                gaitMesh.RecalculateBounds();
                gaitRestored = true;
            }
            return;
        }

        gaitRestored = false;
        float b = gaitBlend;
        float pL = gaitPhase;
        float pR = gaitPhase + Mathf.PI;
        float sinL = Mathf.Sin(pL), cosL = Mathf.Cos(pL);
        float sinR = -sinL, cosR = -cosL;
        float cos2 = Mathf.Cos(2f * pL);

        // Inverted-pendulum vertical rise: peaks at passing stance, dips at double-support contact.
        float rise = (-0.028f + 0.038f * cos2) * b;
        float lean = -0.035f * b;

        // Articulated legs (hip -> knee -> ankle)
        float hipL = 0.38f * sinL * b;
        float hipR = 0.38f * sinR * b;
        float flxL = Mathf.Max(0f, Mathf.Cos(pL + 0.30f));
        float flxR = Mathf.Max(0f, Mathf.Cos(pR + 0.30f));
        float kneeL = -(0.60f * flxL * flxL + 0.07f * Mathf.Max(0f, Mathf.Sin(pL - 0.30f))) * b;
        float kneeR = -(0.60f * flxR * flxR + 0.07f * Mathf.Max(0f, Mathf.Sin(pR - 0.30f))) * b;
        float ankL = (0.20f * sinL + 0.14f * Mathf.Max(0f, cosL)) * b;
        float ankR = (0.20f * sinR + 0.14f * Mathf.Max(0f, cosR)) * b;

        // Opposite articulated arms (shoulder -> elbow)
        float shL = 0.34f * sinR * b;
        float shR = 0.34f * sinL * b;
        float elL = (0.14f + 0.22f * Mathf.Max(0f, sinR)) * b;
        float elR = (0.14f + 0.22f * Mathf.Max(0f, sinL)) * b;

        // Subtle phase-lagged rigid pack bounce & counter-pitch
        float packLag = Mathf.Cos(2f * pL - 0.50f);
        float packRise = rise + 0.009f * packLag * b;
        float packPitch = 0.022f * packLag * b;

        float leanC = Mathf.Cos(lean), leanS = Mathf.Sin(lean);
        float packC = Mathf.Cos(packPitch), packS = Mathf.Sin(packPitch);
        float maxSqr = 0f;
        int n = gaitBase.Length;

        for (int i = 0; i < n; i++)
        {
            var src = gaitBase[i];
            float x = src.x, y = src.y, z = src.z;
            byte part = gaitPart[i];

            switch (part)
            {
                case GaitLegL:
                    GaitRotYZ(ref y, ref z, 0.090f, 0.052f, ankL * gaitW2[i]);
                    GaitRotYZ(ref y, ref z, 0.558f, 0.052f, kneeL * gaitW1[i]);
                    GaitRotYZ(ref y, ref z, 1.010f, 0.050f, hipL * gaitW0[i]);
                    y += rise;
                    break;
                case GaitLegR:
                    GaitRotYZ(ref y, ref z, 0.090f, 0.052f, ankR * gaitW2[i]);
                    GaitRotYZ(ref y, ref z, 0.558f, 0.052f, kneeR * gaitW1[i]);
                    GaitRotYZ(ref y, ref z, 1.010f, 0.050f, hipR * gaitW0[i]);
                    y += rise;
                    break;
                case GaitArmL:
                    GaitRotYZ(ref y, ref z, 1.170f, 0.045f, elL * gaitW1[i]);
                    GaitRotYZ(ref y, ref z, 1.375f, 0.051f, shL * gaitW0[i]);
                    x -= 0.012f * b * gaitW0[i];
                    GaitRotYZCS(ref y, ref z, 1.010f, 0.050f, leanC, leanS);
                    y += rise;
                    break;
                case GaitArmR:
                    GaitRotYZ(ref y, ref z, 1.170f, 0.045f, elR * gaitW1[i]);
                    GaitRotYZ(ref y, ref z, 1.375f, 0.051f, shR * gaitW0[i]);
                    x += 0.014f * b * gaitW0[i];
                    GaitRotYZCS(ref y, ref z, 1.010f, 0.050f, leanC, leanS);
                    y += rise;
                    break;
                case GaitCloak:
                {
                    float w = gaitW0[i] * b;
                    GaitRotYZCS(ref y, ref z, 1.010f, 0.050f, leanC, leanS);
                    x += 0.014f * w * sinL;
                    y += rise + 0.010f * w;
                    z -= (0.060f + 0.014f * cos2 + 0.028f * gaitW1[i] * sinL) * w;
                    break;
                }
                case GaitSkirt:
                {
                    float w = gaitW0[i] * b;
                    GaitRotYZCS(ref y, ref z, 1.010f, 0.050f, leanC, leanS);
                    y += rise;
                    z -= 0.044f * w * gaitW1[i] * sinL;
                    break;
                }
                case GaitPack:
                    GaitRotYZCS(ref y, ref z, 1.220f, -0.160f, packC, packS);
                    GaitRotYZCS(ref y, ref z, 1.010f, 0.050f, leanC, leanS);
                    y += packRise;
                    break;
                default:
                    GaitRotYZCS(ref y, ref z, 1.010f, 0.050f, leanC, leanS);
                    y += rise;
                    break;
            }

            gaitWork[i] = new Vector3(x, y, z);
            float dx = x - src.x, dy = y - src.y, dz = z - src.z;
            float sqr = dx * dx + dy * dy + dz * dz;
            if (sqr > maxSqr) maxSqr = sqr;
        }

        gaitMesh.vertices = gaitWork;
        gaitMesh.RecalculateBounds();
        GaitDisplacement = Mathf.Sqrt(maxSqr);
    }

    static void GaitRotYZ(ref float y, ref float z, float py, float pz, float ang)
    {
        if (ang == 0f) return;
        GaitRotYZCS(ref y, ref z, py, pz, Mathf.Cos(ang), Mathf.Sin(ang));
    }

    static void GaitRotYZCS(ref float y, ref float z, float py, float pz, float c, float s)
    {
        float dy = y - py, dz = z - pz;
        y = py + dy * c + dz * s;
        z = pz - dy * s + dz * c;
    }

    static float GaitSmooth01(float t)
    {
        if (t <= 0f) return 0f;
        if (t >= 1f) return 1f;
        return t * t * (3f - 2f * t);
    }

    static int GaitFind(int[] p, int x)
    {
        while (p[x] != x)
        {
            p[x] = p[p[x]];
            x = p[x];
        }
        return x;
    }

    static void GaitUnion(int[] p, int a, int b)
    {
        int ra = GaitFind(p, a), rb = GaitFind(p, b);
        if (ra != rb) p[ra] = rb;
    }
}
