using System;
using System.Collections.Generic;
using UnityEngine;

public static class LocalDemo3DCharacterStyling
{
    const string AccessoryName = "Local Mage Hat";

    // Apply after instantiating Resources/Models/Mage, before adding other accessories.
    public static void Apply(GameObject actor)
    {
        if (actor == null) throw new ArgumentNullException(nameof(actor));

        foreach (var renderer in actor.GetComponentsInChildren<MeshRenderer>(true))
        {
            var materials = renderer.sharedMaterials;
            int hair = Find(materials, "M_Auburn");
            int gold = Find(materials, "M_Gold");
            int amber = Find(materials, "M_Amber");
            if (hair < 0 || gold < 0 || amber < 0) continue;
            if (renderer.transform.Find(AccessoryName) != null) return;

            Tint(renderer, materials, "M_Auburn", new Color(.78f, .57f, .22f));
            Tint(renderer, materials, "Copper", new Color(.98f, .78f, .38f));
            Tint(renderer, materials, "M_Teal", new Color(.10f, .20f, .40f));
            Tint(renderer, materials, "M_TealLight", new Color(.20f, .35f, .58f));
            Tint(renderer, materials, "M_TunicCream", new Color(.25f, .40f, .64f));
            Tint(renderer, materials, "M_Amber", new Color(.12f, .68f, .95f), true);

            var hat = new GameObject(AccessoryName);
            hat.transform.SetParent(renderer.transform, false);
            var mesh = MakeHat();
            var dark = new Material(materials[hair]) { name = "Local Mage Hat Dark" };
            if (dark.HasProperty("_Color")) dark.SetColor("_Color", new Color(.045f, .065f, .14f));
            if (dark.HasProperty("_BaseColor")) dark.SetColor("_BaseColor", new Color(.045f, .065f, .14f));
            hat.AddComponent<MeshFilter>().sharedMesh = mesh;
            var hatRenderer = hat.AddComponent<MeshRenderer>();
            hatRenderer.sharedMaterials = new[] { dark, materials[gold], materials[amber] };
            var block = new MaterialPropertyBlock();
            Color blue = new Color(.12f, .68f, .95f);
            block.SetColor("_Color", blue);
            block.SetColor("_BaseColor", blue);
            block.SetColor("_EmissionColor", blue * 1.2f);
            hatRenderer.SetPropertyBlock(block, 2);
            var lifetime = hat.AddComponent<LocalDemo3DCharacterStylingLifetime>();
            lifetime.mesh = mesh;
            lifetime.material = dark;
            return;
        }

        Debug.LogWarning("Local mage styling needs the original Mage.fbx mesh and materials.", actor);
    }

    static int Find(Material[] materials, string name)
    {
        for (int i = 0; i < materials.Length; i++)
            if (materials[i] != null && (materials[i].name == name ||
                materials[i].name == name + " (Instance)"))
                return i;
        return -1;
    }

    static void Tint(MeshRenderer renderer, Material[] materials, string name, Color color, bool glow = false)
    {
        int index = Find(materials, name);
        if (index < 0) return;
        var block = new MaterialPropertyBlock();
        renderer.GetPropertyBlock(block, index);
        block.SetColor("_Color", color);
        block.SetColor("_BaseColor", color);
        if (glow) block.SetColor("_EmissionColor", color * 1.2f);
        renderer.SetPropertyBlock(block, index);
    }

    static Mesh MakeHat()
    {
        const int segments = 32;
        var vertices = new List<Vector3>();
        var dark = new List<int>();
        var gold = new List<int>();
        var gem = new List<int>();

        // The FBX is a single 1.8 m mesh; the hair crown is at y=1.797.
        // A low brim intersects the hair cap slightly rather than floating above it.
        Ring(vertices, 1.755f, -.003f, -.016f, .263f, .218f, segments);
        Ring(vertices, 1.765f, -.003f, -.016f, .263f, .218f, segments);
        Ring(vertices, 1.765f, -.003f, -.016f, .155f, .145f, segments);
        Ring(vertices, 1.835f, -.003f, -.016f, .138f, .129f, segments);
        Ring(vertices, 1.995f, .018f, -.016f, .075f, .070f, segments);
        Ring(vertices, 2.105f, .070f, -.016f, .008f, .008f, segments);
        for (int i = 0; i < 5; i++) Connect(dark, i * segments, (i + 1) * segments, segments);
        // Underside extends back to the crown, so the brim is visible from below.
        Ring(vertices, 1.755f, -.003f, -.016f, .145f, .135f, segments);
        Connect(dark, 6 * segments, 0, segments);

        Ring(vertices, 1.782f, -.003f, -.016f, .154f, .144f, segments);
        Ring(vertices, 1.813f, -.003f, -.016f, .147f, .137f, segments);
        Connect(gold, 7 * segments, 8 * segments, segments);

        // Small faceted jewel on each side makes the hat readable from either camera direction.
        Jewel(vertices, gem, new Vector3(-.003f, 1.801f, .130f));
        Jewel(vertices, gem, new Vector3(-.003f, 1.801f, -.162f));

        var mesh = new Mesh { name = "Local Mage Hat Mesh" };
        mesh.SetVertices(vertices);
        mesh.subMeshCount = 3;
        mesh.SetTriangles(dark, 0);
        mesh.SetTriangles(gold, 1);
        mesh.SetTriangles(gem, 2);
        mesh.RecalculateNormals();
        mesh.RecalculateBounds();
        return mesh;
    }

    static void Ring(List<Vector3> vertices, float y, float x, float z, float rx, float rz, int segments)
    {
        for (int i = 0; i < segments; i++)
        {
            float angle = 2 * Mathf.PI * i / segments;
            vertices.Add(new Vector3(x + Mathf.Cos(angle) * rx, y, z + Mathf.Sin(angle) * rz));
        }
    }

    static void Connect(List<int> triangles, int lower, int upper, int segments)
    {
        for (int i = 0; i < segments; i++)
        {
            int next = (i + 1) % segments;
            triangles.Add(lower + i); triangles.Add(upper + i); triangles.Add(upper + next);
            triangles.Add(lower + i); triangles.Add(upper + next); triangles.Add(lower + next);
        }
    }

    static void Jewel(List<Vector3> vertices, List<int> triangles, Vector3 center)
    {
        int start = vertices.Count;
        vertices.Add(center + Vector3.up * .027f);
        vertices.Add(center + Vector3.right * .018f);
        vertices.Add(center + Vector3.forward * .012f);
        vertices.Add(center + Vector3.left * .018f);
        vertices.Add(center + Vector3.back * .012f);
        vertices.Add(center + Vector3.down * .027f);
        for (int i = 0; i < 4; i++)
        {
            int a = start + 1 + i, b = start + 1 + (i + 1) % 4;
            triangles.Add(start); triangles.Add(b); triangles.Add(a);
            triangles.Add(start + 5); triangles.Add(a); triangles.Add(b);
        }
    }
}

internal sealed class LocalDemo3DCharacterStylingLifetime : MonoBehaviour
{
    internal Mesh mesh;
    internal Material material;

    void OnDestroy()
    {
        if (mesh != null) Destroy(mesh);
        if (material != null) Destroy(material);
    }
}
