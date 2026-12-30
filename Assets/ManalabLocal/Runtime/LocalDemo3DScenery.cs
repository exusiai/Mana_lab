using System;
using System.Collections.Generic;
using UnityEngine;

public static class LocalDemo3DScenery
{
    public static void Build(Transform root, ManalabRegion region)
    {
        if (root == null) throw new ArgumentNullException(nameof(root));

        string[] names;
        switch (region)
        {
            case ManalabRegion.Town:
                names = new[] { "Cottage", "Lantern", "Gate", "Flowers", "Tree" };
                break;
            case ManalabRegion.ResourceField:
                names = new[] { "Tree", "Fir", "Flowers", "Lantern" };
                break;
            case ManalabRegion.Dungeon:
            case ManalabRegion.Ending:
                names = new[] { "Gate", "Pillar", "Crystal", "Altar", "Lantern" };
                break;
            default:
                throw new ArgumentOutOfRangeException(nameof(region), region, "Unknown scenery region");
        }

        var models = new Dictionary<string, GameObject>();
        foreach (var name in names)
        {
            var model = Resources.Load<GameObject>("Models/" + name);
            if (model == null)
            {
                string message = "Local demo scenery requires Resources/Models/" + name;
                if (name == names[0])
                {
                    Debug.LogError(message);
                    throw new InvalidOperationException(message);
                }
                Debug.LogWarning(message + " (optional decoration omitted)");
                continue;
            }
            models.Add(name, model);
        }

        switch (region)
        {
            case ManalabRegion.Town:
                BuildTown(root, models);
                break;
            case ManalabRegion.ResourceField:
                BuildField(root, models);
                break;
            default:
                BuildRuins(root, models, region == ManalabRegion.Ending);
                break;
        }
    }

    static void BuildTown(Transform root, Dictionary<string, GameObject> models)
    {
        Block(root, "Town meadow", 0, -.18f, 0, 20, .24f, 14, "899e72");
        Block(root, "Town road", 0, -.045f, 0, 7.2f, .03f, 14, "ae9c80");
        Block(root, "Town west lane", -5.7f, -.045f, 0, 4.2f, .03f, 1.8f, "ae9c80");
        Block(root, "Town east lane", 5.7f, -.045f, 0, 4.2f, .03f, 1.8f, "ae9c80");
        TownPaving(root);

        Model(root, models, "Cottage", -7.85f, 3.1f, .55f, 22);
        Model(root, models, "Cottage", 7.85f, 3.1f, .55f, -22);
        Model(root, models, "Cottage", -7.85f, -3.2f, .55f, 18);
        Model(root, models, "Cottage", 7.85f, -3.2f, .55f, -18);
        Model(root, models, "Cottage", -5.25f, 5.85f, .4f, 15);
        Model(root, models, "Cottage", 5.25f, 5.85f, .4f, -15);
        Model(root, models, "Gate", 0, 6.35f, .46f, 0);
        Model(root, models, "Lantern", -3.65f, 5.4f, .72f, 0);
        Model(root, models, "Lantern", 3.65f, 5.4f, .72f, 0);
        Model(root, models, "Lantern", -3.95f, -4.5f, .68f, 0);
        Model(root, models, "Lantern", 3.95f, -4.5f, .68f, 0);
        Model(root, models, "Tree", -8.9f, 0, .4f, 20);
        Model(root, models, "Tree", 8.9f, 0, .4f, -20);
        Model(root, models, "Flowers", -8.4f, -5.1f, 1, 25);
        Model(root, models, "Flowers", 8.4f, -5.1f, 1, -35);
        Model(root, models, "Flowers", -6.75f, 1.35f, .85f, 15);
        Model(root, models, "Flowers", 6.75f, 1.35f, .85f, -15);

        Block(root, "Town wooden crate", -6.1f, .22f, -1.2f, .44f, .44f, .44f, "79563d");
        Block(root, "Town wooden crate", 6.1f, .22f, -1.2f, .44f, .44f, .44f, "866044");
        TownBench(root, -5.2f, 2.1f);
        TownBench(root, 5.2f, 2.1f);
    }

    static void TownPaving(Transform root)
    {
        string[] colors = { "c5b69a", "d1c2a5", "bbaa90", "c9baa1" };
        for (int row = 0; row < 13; row++)
        {
            float z = -6.25f + row * 1.04f;
            for (int column = 0; column < 7; column++)
            {
                float x = -2.85f + column * .95f + (row % 2 == 0 ? .08f : -.08f);
                Block(root, "Town paving", x, -.025f, z, .88f, .025f, .94f,
                    colors[(row * 3 + column) % colors.Length]);
            }
        }
        for (int side = -1; side <= 1; side += 2)
            for (int column = 0; column < 4; column++)
                for (int row = 0; row < 2; row++)
                    Block(root, "Town lane paving", side * (4.1f + column * .95f),
                        -.025f, row == 0 ? -.46f : .46f, .88f, .025f, .84f,
                        colors[(column + row) % colors.Length]);
    }

    static void TownBench(Transform root, float x, float z)
    {
        Block(root, "Town bench seat", x, .42f, z, 1.1f, .12f, .4f, "8c6748");
        Block(root, "Town bench leg", x - .4f, .2f, z, .12f, .4f, .3f, "674a35");
        Block(root, "Town bench leg", x + .4f, .2f, z, .12f, .4f, .3f, "674a35");
    }

    static void BuildField(Transform root, Dictionary<string, GameObject> models)
    {
        Block(root, "Field meadow", 0, -.18f, 0, 13, .24f, 8.8f, "658b55");
        Block(root, "Field trail", 0, -.045f, 0, 1.65f, .03f, 8.8f, "8c8060");
        Pavers(root, "Trail stones", "a59b7b", .62f);

        Model(root, models, "Tree", -5.35f, 2.65f, .45f, 25);
        Model(root, models, "Tree", 5.35f, 2.65f, .45f, -30);
        Model(root, models, "Fir", -3.9f, 3.55f, .36f, 12);
        Model(root, models, "Fir", 3.9f, 3.55f, .36f, -15);
        Model(root, models, "Fir", -5.65f, -.65f, .36f, 20);
        Model(root, models, "Fir", 5.65f, -.65f, .36f, -20);
        Model(root, models, "Flowers", -4.8f, .75f, 1.2f, 15);
        Model(root, models, "Flowers", 4.8f, 1.1f, 1.2f, -35);
        Model(root, models, "Flowers", -5.6f, -2.35f, .9f, 45);
        Model(root, models, "Flowers", 5.6f, -2.35f, .9f, -45);
        Model(root, models, "Lantern", -2.9f, 3.55f, .65f, 0);
    }

    static void BuildRuins(Transform root, Dictionary<string, GameObject> models, bool ending)
    {
        Block(root, "Ruins floor", 0, -.18f, 0, 13, .24f, 8.8f,
            ending ? "454c55" : "5b635f");
        Block(root, "Ruins central way", 0, -.045f, 0, 2.5f, .03f, 8.8f,
            ending ? "697178" : "81877b");
        Pavers(root, "Ruins paving", ending ? "89918d" : "a2a496", .94f);

        Model(root, models, "Gate", 0, 3.95f, .55f, 0);
        Model(root, models, "Pillar", -4.1f, 3.45f, .68f, 0);
        Model(root, models, "Pillar", 4.1f, 3.45f, .68f, 0);
        Model(root, models, "Pillar", -5.65f, 1.2f, .48f, 0);
        Model(root, models, "Pillar", 5.65f, 1.2f, .48f, 0);
        Model(root, models, "Crystal", -5.15f, 2.55f, .8f, 0);
        Model(root, models, "Altar", 5.05f, 2.65f, .65f, -18);
        Model(root, models, "Lantern", -3.1f, 3.8f, .65f, 0);
        Model(root, models, "Lantern", 3.1f, 3.8f, .65f, 0);
    }

    static void Pavers(Transform root, string name, string color, float width)
    {
        for (int row = 0; row < 8; row++)
        {
            float z = -3.75f + row;
            for (int column = 0; column < 2; column++)
            {
                float x = column == 0 ? -.48f : .48f;
                Block(root, name, x, -.025f, z, width, .025f, .75f, color);
            }
        }
    }

    static void Model(Transform root, Dictionary<string, GameObject> models,
        string name, float x, float z, float scale, float yaw)
    {
        if (!models.TryGetValue(name, out var prefab)) return;
        var instance = UnityEngine.Object.Instantiate(prefab, root);
        instance.name = name;
        instance.transform.localPosition = new Vector3(x, 0, z);
        instance.transform.localRotation = Quaternion.Euler(0, yaw, 0);
        instance.transform.localScale = Vector3.one * scale;
        foreach (var collider in instance.GetComponentsInChildren<Collider>(true))
            collider.enabled = false;
    }

    static void Block(Transform root, string name, float x, float y, float z,
        float width, float height, float depth, string hex)
    {
        var block = GameObject.CreatePrimitive(PrimitiveType.Cube);
        block.name = name;
        block.transform.SetParent(root, false);
        block.transform.localPosition = new Vector3(x, y, z);
        block.transform.localScale = new Vector3(width, height, depth);
        var collider = block.GetComponent<Collider>();
        collider.enabled = false;
        UnityEngine.Object.Destroy(collider);

        if (!ColorUtility.TryParseHtmlString("#" + hex, out var color))
            throw new ArgumentException("Invalid scenery color: " + hex);
        var properties = new MaterialPropertyBlock();
        properties.SetColor("_Color", color);
        properties.SetColor("_BaseColor", color);
        block.GetComponent<Renderer>().SetPropertyBlock(properties);
    }
}
