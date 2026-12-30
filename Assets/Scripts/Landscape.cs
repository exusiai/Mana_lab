using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

public partial class Frontier
{
    void Landscape()
    {
        eye.farClipPlane = 220f;
        eye.backgroundColor = Tint("7fb9e8");

        RenderSettings.ambientMode = AmbientMode.Trilight;
        RenderSettings.ambientSkyColor = Tint("b1c8ed");
        RenderSettings.ambientEquatorColor = Tint("899bc0");
        RenderSettings.ambientGroundColor = Tint("807363");
        RenderSettings.fog = true;
        RenderSettings.fogMode = FogMode.Linear;
        RenderSettings.fogColor = Tint("b6d9ee");
        RenderSettings.fogStartDistance = 22f;
        RenderSettings.fogEndDistance = 80f;

        var sun = new GameObject("Dawn").AddComponent<Light>();
        sun.type = LightType.Directional;
        sun.color = Tint("ffe1ab");
        sun.intensity = 1.36f;
        sun.shadows = LightShadows.Soft;
        sun.shadowStrength = .82f;
        sun.transform.rotation = Quaternion.Euler(32f, 133f, 0f);
        var fill = new GameObject("Sky bounce").AddComponent<Light>();
        fill.type = LightType.Directional;
        fill.color = Tint("c4ddff");
        fill.intensity = .32f;
        fill.transform.rotation = Quaternion.Euler(28,-25,0);
        if (SystemInfo.graphicsDeviceType != GraphicsDeviceType.Null)
            eye.gameObject.AddComponent<ForestLight>().Setup(sun);

        var root = new GameObject("Landscape").transform;

        // Matte base material cloned from active pipeline's default primitive material
        var probe = GameObject.CreatePrimitive(PrimitiveType.Cube);
        var baseMat = MakeMatteMaterial(probe.GetComponent<Renderer>().sharedMaterial, "ffffff");
        Destroy(probe);

        // Luminous sunlit yellow-green meadow floor
        var meadow = Block("Meadow", new Vector3(0f, -0.26f, 12f), new Vector3(140f, 0.5f, 150f), "7cb356");
        meadow.SetParent(root);
        var meadowRenderer = meadow.GetComponent<Renderer>();
        meadowRenderer.sharedMaterial = MakeMatteMaterial(baseMat, "7cb356");

        // Softly layered receding blue hills & white cloudbanks
        BuildHills(root, baseMat);
        BuildClouds(root, baseMat);

        BuildCastle(root, baseMat, new Vector3(18f, 0f, 44f));

        // Irregular moss flagstone path along z[-23, 24]
        BuildFlagstonePath(root, baseMat);

        // Varied sunlit meadow patches, short shoulder grass, wildflowers & low mossy rocks
        BuildShoulderGroundCover(root, baseMat);

        // Lush tall grass tufts along outer edges (never blocking x[-7,7] z[-11,14])
        BuildGrassDrifts(root, baseMat);
        MeadowBlades(root, baseMat);

        // Gothic arch gate at z = 0
        var gate = Model("Gate", Vector3.zero, "a49c8d", 3f);
        gate.localScale = Vector3.one * .85f;
        gate.SetParent(root);

        // Framing large overhanging broadleaf tree at left foreground x=-6, z=-5
        PlaceModel(root, "Tree", new Vector3(-6f, 0f, -5f), "4b8a46", 5f, 22f, 1.45f);

        // Quiet cottages nestled to the sides
        PlaceModel(root, "Cottage", new Vector3(-12.2f, 0f, -5.8f), "dfd2be", 5f, 34f, 1f);
        PlaceModel(root, "Cottage", new Vector3(12.8f, 0f, 3.2f), "d6c8b4", 5f, -42f, 1f);

        // Side forest perimeter (no curtain of trees north so sky, hills & castle remain open)
        PlaceForestPerimeter(root);

        // Wildflower clusters along path edges and cottages
        PlaceFlowerClusters(root);

        BuildOuterTrails(root, baseMat);
        PlaceOuterClearings(root);
        BuildOuterRiver(root, baseMat);
    }

    static bool IsOuterRiver(float x, float z, float margin = 0f)
    {
        if (z < -22f - margin || z > -9f + margin) return false;
        float sampleZ = Mathf.Clamp(z, -22f, -9f);
        return Mathf.Abs(x - OuterRiverCenter(sampleZ)) <= OuterRiverHalfWidth(sampleZ) + .8f + margin;
    }

    static float OuterRiverCenter(float z)
    {
        float t = Mathf.Clamp01((z + 16.8f) / 6.7f);
        return 10.8f + 5f * t * t * (3f - 2f * t) + .18f * Mathf.Sin((z + 16.8f) * .68f);
    }

    static float OuterRiverHalfWidth(float z)
    {
        return 1.5f + .12f * Mathf.Sin(z * 1.05f) + .06f * Mathf.Sin(z * 2.17f);
    }

    static bool IsRiverQuestRoute(float x, float z)
    {
        return x >= 2.2f && x <= 8.6f && z >= -20f && z <= -10.2f;
    }

    static void MeadowBlades(Transform root, Material material)
    {
        var random = new System.Random(55);
        float Unit() => (float)random.NextDouble();
        foreach (string color in new[]{"699c46","97bf51","b1d765"})
        {
            var points = new List<Vector3>();
            var indices = new List<int>();
            for (int i=0;i<900;i++)
            {
                var center = new Vector3((i%2==0 ? 1 : -1)*(2.05f+Unit()*9),-.015f,Unit()*42-19);
                float height = .08f + Unit()*.21f;
                for (int j=0;j<16;j++)
                {
                    var foot = center + new Vector3(Unit()-.5f,0,Unit()-.5f);
                    var edge = Quaternion.Euler(0,Unit()*180,0)*Vector3.right*.032f;
                    var tip = foot+new Vector3(.03f+Unit()*.09f,height*(.55f+Unit()*.55f),0);
                    if (IsOuterRiver(foot.x, foot.z)) continue;
                    int k = points.Count;
                    points.Add(foot-edge);
                    points.Add(foot+edge);
                    points.Add(tip);
                    indices.Add(k); indices.Add(k+1); indices.Add(k+2);
                    indices.Add(k+2); indices.Add(k+1); indices.Add(k);
                }
            }
            var mesh = new Mesh {name="Meadow blades"};
            mesh.SetVertices(points);
            mesh.SetTriangles(indices,0);
            mesh.normals = System.Array.ConvertAll(points.ToArray(), _ => Vector3.up);
            var patch = new GameObject(mesh.name);
            patch.transform.SetParent(root);
            patch.AddComponent<MeshFilter>().sharedMesh = mesh;
            var renderer = patch.AddComponent<MeshRenderer>();
            renderer.sharedMaterial = MakeMatteMaterial(material,color);
            renderer.shadowCastingMode = ShadowCastingMode.Off;
        }
    }

    void BuildHills(Transform root, Material baseMat)
    {
        var nearHills = new List<CombineInstance>();
        var midHills = new List<CombineInstance>();
        var farHills = new List<CombineInstance>();

        var sphereMesh = GetPrimitiveMesh(PrimitiveType.Sphere);

        // Sunlit rolling meadow knolls flanking left and right
        AddHill(nearHills, sphereMesh, new Vector3(-26f, -1.5f, 8f), new Vector3(22f, 6.0f, 26f));
        AddHill(nearHills, sphereMesh, new Vector3(28f, -1.6f, 4f), new Vector3(22f, 5.8f, 26f));
        AddHill(nearHills, sphereMesh, new Vector3(-24f, -1.4f, 28f), new Vector3(24f, 6.5f, 22f));
        AddHill(nearHills, sphereMesh, new Vector3(30f, -1.4f, 26f), new Vector3(24f, 6.2f, 22f));

        // Mid-ground cool teal-blue hills receding behind clearing
        AddHill(midHills, sphereMesh, new Vector3(-22f, -2.4f, 48f), new Vector3(38f, 11.5f, 26f));
        AddHill(midHills, sphereMesh, new Vector3(26f, -2.4f, 52f), new Vector3(40f, 12.0f, 26f));
        AddHill(midHills, sphereMesh, new Vector3(-2f, -3.0f, 60f), new Vector3(42f, 11.0f, 24f));

        // Far soft blue ridges
        AddHill(farHills, sphereMesh, new Vector3(-34f, -3.5f, 78f), new Vector3(56f, 18.5f, 30f));
        AddHill(farHills, sphereMesh, new Vector3(6f, -3.8f, 86f), new Vector3(62f, 19.5f, 32f));
        AddHill(farHills, sphereMesh, new Vector3(42f, -3.5f, 76f), new Vector3(54f, 18.0f, 30f));

        CreateCombinedMeshObject("Hills_Near", root, nearHills, baseMat, "6aa056", false);
        CreateCombinedMeshObject("Hills_Mid", root, midHills, baseMat, "739eb8", false);
        CreateCombinedMeshObject("Hills_Far", root, farHills, baseMat, "8ab0cc", false);
    }

    void BuildClouds(Transform root, Material baseMat)
    {
        var clouds = new List<CombineInstance>();
        var sphereMesh = GetPrimitiveMesh(PrimitiveType.Sphere);

        // Billowing anime cumulus cloudbanks along distant horizon
        var banks = new[]
        {
            new Vector3(-32f, 17f, 88f),
            new Vector3(-10f, 19f, 96f),
            new Vector3(16f, 18f, 94f),
            new Vector3(38f, 16f, 86f)
        };

        var rng = new System.Random(3041);
        for (int b = 0; b < banks.Length; b++)
        {
            Vector3 c = banks[b];
            for (int p = 0; p < 6; p++)
            {
                float ox = (p - 2.5f) * 3.8f + (float)(rng.NextDouble() - 0.5) * 1.4f;
                float oy = (1f - Mathf.Abs(p - 2.5f) * 0.28f) * 2.2f + (float)(rng.NextDouble() - 0.5) * 0.8f;
                float oz = (float)(rng.NextDouble() - 0.5) * 3.0f;
                float sx = 7.5f + (float)rng.NextDouble() * 4.5f;
                float sy = 3.2f + (float)rng.NextDouble() * 2.2f;
                float sz = 5.0f + (float)rng.NextDouble() * 2.5f;

                clouds.Add(new CombineInstance
                {
                    mesh = sphereMesh,
                    transform = Matrix4x4.TRS(c + new Vector3(ox, oy, oz), Quaternion.identity, new Vector3(sx, sy, sz))
                });
            }
        }

        var go = CreateCombinedMeshObject("Clouds", root, clouds, baseMat, "f5f9fd", false);
        if (go != null)
        {
            var mr = go.GetComponent<MeshRenderer>();
            mr.shadowCastingMode = ShadowCastingMode.Off;
            mr.receiveShadows = false;
        }
    }

    void BuildCastle(Transform root, Material baseMat, Vector3 origin)
    {
        var walls = new List<CombineInstance>();
        var roofs = new List<CombineInstance>();

        var cubeMesh = GetPrimitiveMesh(PrimitiveType.Cube);
        var cylMesh = GetPrimitiveMesh(PrimitiveType.Cylinder);
        var coneMesh = CreateConeMesh(12);

        // Curtain walls & central keep
        AddPart(walls, cubeMesh, origin + new Vector3(0f, 3.2f, 0f), new Vector3(6.8f, 6.4f, 4.8f));
        AddPart(walls, cubeMesh, origin + new Vector3(-4.2f, 2.0f, 0.4f), new Vector3(3.2f, 4.0f, 3.2f));
        AddPart(walls, cubeMesh, origin + new Vector3(4.0f, 2.2f, -0.2f), new Vector3(3.4f, 4.4f, 3.4f));

        // Battlements (crenellated merlons along keep & curtain walls)
        for (int i = -3; i <= 3; i++)
        {
            AddPart(walls, cubeMesh, origin + new Vector3(i * 0.95f, 6.75f, -2.15f), new Vector3(0.48f, 0.7f, 0.45f));
            AddPart(walls, cubeMesh, origin + new Vector3(i * 0.95f, 6.75f, 2.15f), new Vector3(0.48f, 0.7f, 0.45f));
        }
        for (int i = -1; i <= 1; i++)
        {
            AddPart(walls, cubeMesh, origin + new Vector3(-4.2f + i * 1.0f, 4.3f, -1.0f), new Vector3(0.45f, 0.6f, 0.4f));
            AddPart(walls, cubeMesh, origin + new Vector3(4.0f + i * 1.0f, 4.7f, -1.7f), new Vector3(0.45f, 0.6f, 0.4f));
        }

        // Clustered fairytale towers with slate-blue conical spires
        var towers = new[]
        {
            new Vector4(0f, 11.5f, 0.3f, 2.4f),
            new Vector4(-3.1f, 8.8f, -1.5f, 1.7f),
            new Vector4(3.0f, 9.2f, -1.6f, 1.8f),
            new Vector4(-5.4f, 6.8f, 0.6f, 1.5f),
            new Vector4(5.2f, 7.2f, 0.4f, 1.6f),
            new Vector4(1.4f, 9.8f, 1.9f, 1.6f)
        };

        for (int i = 0; i < towers.Length; i++)
        {
            float tx = towers[i].x;
            float th = towers[i].y;
            float tz = towers[i].z;
            float diam = towers[i].w;

            AddPart(walls, cylMesh, origin + new Vector3(tx, th * 0.5f, tz), new Vector3(diam, th * 0.5f, diam));
            AddPart(walls, cylMesh, origin + new Vector3(tx, th + 0.25f, tz), new Vector3(diam * 1.16f, 0.28f, diam * 1.16f));

            float roofH = diam * 1.65f + 1.2f;
            AddPart(roofs, coneMesh, origin + new Vector3(tx, th + 0.48f, tz), new Vector3(diam * 1.28f, roofH, diam * 1.28f));
        }

        CreateCombinedMeshObject("Castle_Walls", root, walls, baseMat, "92a7c0", true);
        CreateCombinedMeshObject("Castle_Roofs", root, roofs, baseMat, "48688f", true);
    }

    void BuildFlagstonePath(Transform root, Material baseMat)
    {
        var warmStones = new List<CombineInstance>();
        var slateStones = new List<CombineInstance>();
        var mossStones = new List<CombineInstance>();
        var cubeMesh = GetPrimitiveMesh(PrimitiveType.Cube);

        var rng = new System.Random(4207);

        for (int i = 0; i < 74; i++)
        {
            float t = i / 73f;
            float z = Mathf.Lerp(-23.0f, 24.0f, t);
            float centerX = Mathf.Sin(z * 0.24f) * 0.65f;

            int rowCount = (i % 3 == 0) ? 3 : 2;
            for (int c = 0; c < rowCount; c++)
            {
                float offset = (c - (rowCount - 1) * 0.5f) * 1.15f + (float)(rng.NextDouble() - 0.5) * 0.25f;
                float x = centerX + offset;
                float sx = 0.85f + (float)rng.NextDouble() * 0.65f;
                float sz = 0.52f + (float)rng.NextDouble() * 0.42f;
                float yaw = (float)(rng.NextDouble() - 0.5) * 18f;
                float y = 0.015f + (float)rng.NextDouble() * 0.01f;

                var ci = new CombineInstance
                {
                    mesh = cubeMesh,
                    transform = Matrix4x4.TRS(
                        new Vector3(x, y, z + (float)(rng.NextDouble() - 0.5) * 0.18f),
                        Quaternion.Euler(0f, yaw, 0f),
                        new Vector3(sx, 0.05f, sz))
                };

                int bucket = (i + c) % 3;
                if (bucket == 0) warmStones.Add(ci);
                else if (bucket == 1) slateStones.Add(ci);
                else mossStones.Add(ci);
            }

            if (i % 2 == 0)
            {
                float side = (i % 4 == 0) ? -1f : 1f;
                float cx = centerX + side * (1.85f + (float)rng.NextDouble() * 0.4f);
                mossStones.Add(new CombineInstance
                {
                    mesh = cubeMesh,
                    transform = Matrix4x4.TRS(
                        new Vector3(cx, 0.012f, z),
                        Quaternion.Euler(0f, (float)rng.NextDouble() * 40f, 0f),
                        new Vector3(0.42f, 0.04f, 0.36f))
                });
            }
        }

        CreateCombinedMeshObject("Path_WarmStone", root, warmStones, baseMat, "c5bca4", true);
        CreateCombinedMeshObject("Path_SlateStone", root, slateStones, baseMat, "a3a598", true);
        CreateCombinedMeshObject("Path_MossStone", root, mossStones, baseMat, "869c77", true);
    }

    void BuildShoulderGroundCover(Transform root, Material baseMat)
    {
        var turfPatches = new List<CombineInstance>();
        var shortGrass = new List<CombineInstance>();
        var wildflowerGold = new List<CombineInstance>();
        var wildflowerRose = new List<CombineInstance>();
        var wildflowerSky = new List<CombineInstance>();
        var mossyRocks = new List<CombineInstance>();

        var cubeMesh = GetPrimitiveMesh(PrimitiveType.Cube);
        var sphereMesh = GetPrimitiveMesh(PrimitiveType.Sphere);
        var rng = new System.Random(6029);

        for (int i = 0; i < 50; i++)
        {
            float z = -23.5f + (float)rng.NextDouble() * 48f;
            float side = (i % 2 == 0) ? -1f : 1f;
            float x = side * (2.6f + (float)rng.NextDouble() * 9.5f);
            float sx = 2.0f + (float)rng.NextDouble() * 2.8f;
            float sz = 1.8f + (float)rng.NextDouble() * 2.5f;
            var patch = new CombineInstance
            {
                mesh = sphereMesh,
                transform = Matrix4x4.TRS(
                    new Vector3(x, -0.02f, z),
                    Quaternion.Euler(0f, (float)rng.NextDouble() * 180f, 0f),
                    new Vector3(sx, 0.06f, sz))
            };
            if (!IsOuterRiver(x, z, 1.4f)) turfPatches.Add(patch);
        }

        for (int c = 0; c < 72; c++)
        {
            float z = -22.5f + (float)rng.NextDouble() * 44f;
            float side = (c % 2 == 0) ? -1f : 1f;
            float cx = side * (2.3f + (float)rng.NextDouble() * 4.5f);

            if (Mathf.Abs(cx - (-2f)) < 1.3f && Mathf.Abs(z - (-7f)) < 1.3f) continue;
            if (Mathf.Abs(cx - 1.7f) < 1.3f && Mathf.Abs(z - (-1f)) < 1.3f) continue;

            int blades = 4 + rng.Next(4);
            for (int b = 0; b < blades; b++)
            {
                float bx = cx + (float)(rng.NextDouble() - 0.5) * 0.9f;
                float bz = z + (float)(rng.NextDouble() - 0.5) * 0.9f;
                float h = 0.14f + (float)rng.NextDouble() * 0.16f;
                shortGrass.Add(new CombineInstance
                {
                    mesh = cubeMesh,
                    transform = Matrix4x4.TRS(
                        new Vector3(bx, h * 0.45f, bz),
                        Quaternion.Euler((float)(rng.NextDouble() - 0.5) * 22f, (float)rng.NextDouble() * 180f, (float)(rng.NextDouble() - 0.5) * 22f),
                        new Vector3(0.055f, h, 0.055f))
                });
            }

            if (c % 5 != 0)
            {
                int blooms = 2 + rng.Next(3);
                for (int f = 0; f < blooms; f++)
                {
                    float fx = cx + (float)(rng.NextDouble() - 0.5) * 0.85f;
                    float fz = z + (float)(rng.NextDouble() - 0.5) * 0.85f;
                    float s = 0.08f + (float)rng.NextDouble() * 0.07f;
                    var ci = new CombineInstance
                    {
                        mesh = sphereMesh,
                        transform = Matrix4x4.TRS(
                            new Vector3(fx, 0.14f + (float)rng.NextDouble() * 0.08f, fz),
                            Quaternion.Euler(0f, (float)rng.NextDouble() * 180f, 0f),
                            new Vector3(s * 1.2f, s * 0.7f, s * 1.2f))
                    };
                    int colorIdx = (c + f) % 3;
                    if (colorIdx == 0) wildflowerGold.Add(ci);
                    else if (colorIdx == 1) wildflowerRose.Add(ci);
                    else wildflowerSky.Add(ci);
                }
            }
        }

        for (int r = 0; r < 24; r++)
        {
            float z = -21.5f + (float)rng.NextDouble() * 41f;
            float side = (r % 2 == 0) ? -1f : 1f;
            float rx = side * (3.1f + (float)rng.NextDouble() * 4.2f);

            if (Mathf.Abs(Mathf.Abs(rx) - 3.8f) < 0.9f && (Mathf.Abs(z + 10f) < 1f || Mathf.Abs(z + 4f) < 1f || Mathf.Abs(z - 3f) < 1f || Mathf.Abs(z - 10f) < 1f)) continue;
            if (Mathf.Abs(Mathf.Abs(rx) - 5.0f) < 1.0f && (Mathf.Abs(z - 5f) < 1f || Mathf.Abs(z - 9f) < 1f || Mathf.Abs(z - 13f) < 1f)) continue;

            float sx = 0.38f + (float)rng.NextDouble() * 0.48f;
            float sy = 0.14f + (float)rng.NextDouble() * 0.14f;
            float sz = 0.34f + (float)rng.NextDouble() * 0.44f;
            var rock = new CombineInstance
            {
                mesh = (r % 3 == 0) ? cubeMesh : sphereMesh,
                transform = Matrix4x4.TRS(
                    new Vector3(rx, sy * 0.35f, z),
                    Quaternion.Euler((float)(rng.NextDouble() - 0.5) * 16f, (float)rng.NextDouble() * 360f, (float)(rng.NextDouble() - 0.5) * 16f),
                    new Vector3(sx, sy, sz))
            };
            if (!IsRiverQuestRoute(rx, z) && !IsOuterRiver(rx, z, .6f)) mossyRocks.Add(rock);
        }

        CreateCombinedMeshObject("Meadow_Patches", root, turfPatches, baseMat, "6ea34b", false);
        CreateCombinedMeshObject("Shoulder_Grass", root, shortGrass, baseMat, "8ec460", false);
        CreateCombinedMeshObject("Wildflowers_Gold", root, wildflowerGold, baseMat, "f7dc88", false);
        CreateCombinedMeshObject("Wildflowers_Rose", root, wildflowerRose, baseMat, "ed9fb0", false);
        CreateCombinedMeshObject("Wildflowers_Sky", root, wildflowerSky, baseMat, "bce0fa", false);
        CreateCombinedMeshObject("Shoulder_MossRocks", root, mossyRocks, baseMat, "7c8b75", true);
    }

    void BuildGrassDrifts(Transform root, Material baseMat)
    {
        var grassLight = new List<CombineInstance>();
        var grassDeep = new List<CombineInstance>();
        var cubeMesh = GetPrimitiveMesh(PrimitiveType.Cube);
        var rng = new System.Random(8191);

        for (int i = 0; i < 320; i++)
        {
            float z = -23.5f + (float)rng.NextDouble() * 46f;
            float side = (i % 2 == 0) ? -1f : 1f;
            float x;

            if (z < -11.3f || z > 14.3f)
            {
                x = (float)(rng.NextDouble() * 26.0 - 13.0);
                if (Mathf.Abs(x) < 2.3f) x += side * 2.8f;
            }
            else
            {
                x = side * (7.3f + (float)rng.NextDouble() * 9.5f);
            }

            int blades = 2 + rng.Next(2);
            for (int b = 0; b < blades; b++)
            {
                float bx = x + (float)(rng.NextDouble() - 0.5) * 0.45f;
                float bz = z + (float)(rng.NextDouble() - 0.5) * 0.45f;
                float h = 0.32f + (float)rng.NextDouble() * 0.42f;
                float tiltX = (float)(rng.NextDouble() - 0.5) * 18f;
                float tiltZ = (float)(rng.NextDouble() - 0.5) * 18f;
                float yaw = (float)rng.NextDouble() * 180f;

                var ci = new CombineInstance
                {
                    mesh = cubeMesh,
                    transform = Matrix4x4.TRS(
                        new Vector3(bx, h * 0.45f, bz),
                        Quaternion.Euler(tiltX, yaw, tiltZ),
                        new Vector3(0.07f, h, 0.07f))
                };

                if (((Mathf.Abs(z + 16.8f) < 1.15f || Mathf.Abs(z - 18.9f) < 1.15f)
                    && Mathf.Abs(x) < 13f) || IsOuterRiver(bx, bz)
                    || IsRiverQuestRoute(bx, bz)) continue;

                if ((i + b) % 2 == 0) grassLight.Add(ci);
                else grassDeep.Add(ci);
            }
        }

        CreateCombinedMeshObject("Grass_Light", root, grassLight, baseMat, "96ca65", false);
        CreateCombinedMeshObject("Grass_Deep", root, grassDeep, baseMat, "5c8f4a", false);
    }

    void PlaceForestPerimeter(Transform root)
    {
        var rng = new System.Random(1337);

        // Side groves outside walkable x[-7, 7]; no north curtain so castle & horizon stay open
        for (int i = -10; i <= 10; i++)
        {
            float z = i * 2.1f;
            foreach (int side in new[] { -1, 1 })
            {
                float x = side * (9.2f + (float)rng.NextDouble() * 2.8f);

                // Keep space clear around hero framing tree & cottages
                if (side == -1 && z > -8.2f && z < -3.0f) continue;
                if (side == 1 && z > 0.8f && z < 5.6f) continue;

                // Keep right sightline to castle (x=11, z=36) clear north of z=8
                if (side == 1 && z > 8.0f) x += 5.5f;

                bool useFir = (i + (side > 0 ? 1 : 0)) % 3 == 0;
                string modelName = useFir ? "Fir" : "Tree";
                string hex = useFir ? "3b6b52" : ((i % 2 == 0) ? "4f854d" : "609652");
                float yaw = (float)rng.NextDouble() * 360f;
                float scale = 0.9f + (float)rng.NextDouble() * 0.3f;

                // Open side paths beyond the original playable corridor.
                if (i == -8 || i == 9 || IsOuterRiver(x, z, 1.7f)) continue;
                PlaceModel(root, modelName, new Vector3(x, 0f, z), hex, 5f, yaw, scale);
            }
        }
    }

    void BuildOuterTrails(Transform root, Material baseMat)
    {
        var stones = new List<CombineInstance>();
        var moss = new List<CombineInstance>();
        var cubeMesh = GetPrimitiveMesh(PrimitiveType.Cube);
        var rng = new System.Random(7371);

        foreach (float branchZ in new[] { -16.8f, 18.9f })
        {
            foreach (int side in new[] { -1, 1 })
            {
                for (int i = 0; i < 15; i++)
                {
                    float x = side * (1.7f + i * .76f);
                    float bend = Mathf.Sin((x + branchZ) * .28f) * .28f;
                    for (int row = 0; row < 2; row++)
                    {
                        float z = branchZ + bend + (row == 0 ? -.38f : .38f);
                        var piece = new CombineInstance
                        {
                            mesh = cubeMesh,
                            transform = Matrix4x4.TRS(
                                new Vector3(x, .015f, z),
                                Quaternion.Euler(0f, (float)(rng.NextDouble() - .5) * 15f, 0f),
                                new Vector3(.65f + (float)rng.NextDouble() * .24f, .05f,
                                    .55f + (float)rng.NextDouble() * .18f))
                        };
                        if ((i + row) % 4 == 0) moss.Add(piece);
                        else stones.Add(piece);
                    }
                }
            }
        }

        CreateCombinedMeshObject("OuterTrail_Stone", root, stones, baseMat, "c5bca4", true);
        CreateCombinedMeshObject("OuterTrail_Moss", root, moss, baseMat, "869c77", true);
    }

    void PlaceOuterClearings(Transform root)
    {
        var clearing = new GameObject("Outer_Clearings").transform;
        clearing.SetParent(root, false);

        PlaceModel(clearing, "Cottage", new Vector3(-15.8f, 0f, -18.4f), "dfd2be", 5f, 28f, .95f);
        PlaceModel(clearing, "Cottage", new Vector3(15.8f, 0f, 20.2f), "d6c8b4", 5f, -32f, .95f);

        foreach (int side in new[] { -1, 1 })
        {
            foreach (float z in new[] { -16.8f, 18.9f })
            {
                bool riverBank = side > 0 && z < 0f;
                PlaceModel(clearing, "Lantern", new Vector3(riverBank ? 13.45f : side * 11.6f, 0f, z + 1.1f),
                    "ffbb55", 2f, 0f, .9f);
                PlaceModel(clearing, "Flowers", new Vector3(riverBank ? 13.4f : side * 10.1f, 0f, z - 1.4f),
                    "ed9fb0", .6f, side * 35f, 1f);
            }

            PlaceModel(clearing, "Pillar", new Vector3(side * 7f, 0f, 21f),
                "846055", 3f, 0f, .8f);
            foreach (float z in new[] { -20f, -7f, 7f, 22f })
                PlaceModel(clearing, "Tree", new Vector3(side * 18f, 0f, z),
                    "4f854d", 5f, side * 25f, 1f);
        }
    }

    void BuildOuterRiver(Transform root, Material baseMat)
    {
        var river = new GameObject("River_Environment").transform;
        river.SetParent(root, false);
        var cube = GetPrimitiveMesh(PrimitiveType.Cube);
        var sphere = GetPrimitiveMesh(PrimitiveType.Sphere);
        var waterLight = new List<CombineInstance>();
        var ripples = new List<CombineInstance>();
        var bank = new List<CombineInstance>();
        var grass = new List<CombineInstance>();
        var bridge = new List<CombineInstance>();
        var rng = new System.Random(4621);

        CreateRiverRibbon("River_Bed", river, baseMat, "aaa68a", .006f, .7f);
        CreateRiverRibbon("River_Water", river, baseMat, "609fa6", .022f, 0f);

        for (int i = 0; i < 15; i++)
        {
            float z = -21.7f + i * .86f;
            if (Mathf.Abs(z + 16.8f) < .95f) continue;
            foreach (int side in new[] { -1, 1 })
            {
                float x = OuterRiverCenter(z) + side * (OuterRiverHalfWidth(z) + .13f);
                if (side < 0 && (x - 8f) * (x - 8f) + (z + 19f) * (z + 19f) < 2.25f)
                    continue;
                float size = .24f + (float)rng.NextDouble() * .28f;
                bank.Add(new CombineInstance
                {
                    mesh = i % 4 == 0 ? cube : sphere,
                    transform = Matrix4x4.TRS(
                        new Vector3(x, .045f, z + (float)(rng.NextDouble() - .5) * .35f),
                        Quaternion.Euler(0f, (float)rng.NextDouble() * 180f, 0f),
                        new Vector3(size, .12f + (float)rng.NextDouble() * .1f, size * 1.15f))
                });

                float grassX = x + side * (.4f + (float)rng.NextDouble() * .25f);
                if (!IsRiverQuestRoute(grassX, z))
                    for (int blade = 0; blade < 3; blade++)
                        AddPart(grass, cube,
                            new Vector3(grassX + (blade - 1) * .07f, .09f, z + blade * .06f),
                            new Vector3(.045f, .18f + blade * .025f, .045f));
            }
        }

        float[] glintPositions = { -21.2f, -19.5f, -18.4f, -15.0f, -13.6f, -12.1f, -10.7f };
        for (int i = 0; i < glintPositions.Length; i++)
        {
            float z = glintPositions[i];
            float x = OuterRiverCenter(z) + (float)(rng.NextDouble() - .5) * 2f;
            var glint = new CombineInstance
            {
                mesh = sphere,
                transform = Matrix4x4.TRS(new Vector3(x, .024f, z),
                    Quaternion.Euler(0f, (float)rng.NextDouble() * 180f, 0f),
                    new Vector3(.1f + (float)rng.NextDouble() * .12f, .006f,
                        .1f + (float)rng.NextDouble() * .18f))
            };
            if (i % 3 == 0) ripples.Add(glint);
            else waterLight.Add(glint);
        }

        for (int i = 0; i < 8; i++)
            AddPart(bridge, cube, new Vector3(8.95f + i * .53f, .035f, -16.8f),
                new Vector3(.5f, .03f, 1.4f));

        CreateCombinedMeshObject("River_Water_Light", river, waterLight, baseMat, "7db5b4", false);
        CreateCombinedMeshObject("River_Ripples", river, ripples, baseMat, "a9cfca", false);
        CreateCombinedMeshObject("River_Bank_Stones", river, bank, baseMat, "a9a58f", true);
        CreateCombinedMeshObject("River_Bank_Grass", river, grass, baseMat, "8ab35e", false);
        CreateCombinedMeshObject("River_Bridge", river, bridge, baseMat, "c7b79a", true);
    }

    static void CreateRiverRibbon(string name, Transform parent, Material baseMat,
        string color, float height, float bankWidth)
    {
        const int segments = 48;
        var vertices = new Vector3[(segments + 1) * 2];
        var triangles = new int[segments * 6];
        for (int i = 0; i <= segments; i++)
        {
            float z = Mathf.Lerp(-22f, -9f, i / (float)segments);
            float center = OuterRiverCenter(z);
            float width = OuterRiverHalfWidth(z) + bankWidth;
            vertices[i * 2] = new Vector3(center - width, height, z);
            vertices[i * 2 + 1] = new Vector3(center + width, height, z);
            if (i == segments) continue;
            int vertex = i * 2;
            int triangle = i * 6;
            triangles[triangle] = vertex;
            triangles[triangle + 1] = vertex + 2;
            triangles[triangle + 2] = vertex + 1;
            triangles[triangle + 3] = vertex + 1;
            triangles[triangle + 4] = vertex + 2;
            triangles[triangle + 5] = vertex + 3;
        }

        var mesh = new Mesh { name = name + "_Mesh", vertices = vertices, triangles = triangles };
        mesh.RecalculateNormals();
        mesh.RecalculateBounds();
        var surface = new GameObject(name);
        surface.transform.SetParent(parent, false);
        surface.AddComponent<MeshFilter>().sharedMesh = mesh;
        var renderer = surface.AddComponent<MeshRenderer>();
        renderer.sharedMaterial = MakeMatteMaterial(baseMat, color);
        renderer.shadowCastingMode = ShadowCastingMode.Off;
    }

    void PlaceFlowerClusters(Transform root)
    {
        var spots = new[]
        {
            new Vector3(-7.6f, 0f, -8.5f),
            new Vector3(7.5f, 0f, -7.2f),
            new Vector3(-7.8f, 0f, -2.2f),
            new Vector3(7.6f, 0f, -1.8f),
            new Vector3(-7.5f, 0f, 3.8f),
            new Vector3(7.8f, 0f, 6.2f),
            new Vector3(-7.7f, 0f, 9.2f),
            new Vector3(7.5f, 0f, 11.4f),
            new Vector3(-9.5f, 0f, -4.5f),
            new Vector3(10.0f, 0f, 2.0f),
            new Vector3(-3.2f, 0f, -12.2f),
            new Vector3(3.4f, 0f, -12.0f),
            new Vector3(-3.6f, 0f, -16.5f),
            new Vector3(3.8f, 0f, -18.2f),
            new Vector3(-5.2f, 0f, -20.5f),
            new Vector3(5.0f, 0f, -21.2f),
            new Vector3(-4.2f, 0f, 15.2f),
            new Vector3(4.3f, 0f, 15.0f)
        };

        string[] colors = { "f7dc88", "ed9fb0", "bce0fa", "f7ede2" };
        for (int i = 0; i < spots.Length; i++)
        {
            PlaceModel(root, "Flowers", spots[i], colors[i % colors.Length], 0.6f, i * 47f, 1f);
        }
    }

    static void PlaceModel(Transform root, string name, Vector3 pos, string hex, float height, float yaw, float scale)
    {
        var t = Model(name, pos, hex, height);
        t.SetParent(root);
        t.rotation = Quaternion.Euler(0f, yaw, 0f);
        t.localScale = Vector3.one * scale;
    }

    static void AddHill(List<CombineInstance> list, Mesh mesh, Vector3 pos, Vector3 scale)
    {
        list.Add(new CombineInstance
        {
            mesh = mesh,
            transform = Matrix4x4.TRS(pos, Quaternion.identity, scale)
        });
    }

    static void AddPart(List<CombineInstance> list, Mesh mesh, Vector3 pos, Vector3 scale)
    {
        list.Add(new CombineInstance
        {
            mesh = mesh,
            transform = Matrix4x4.TRS(pos, Quaternion.identity, scale)
        });
    }

    static Mesh GetPrimitiveMesh(PrimitiveType type)
    {
        var go = GameObject.CreatePrimitive(type);
        var mesh = go.GetComponent<MeshFilter>().sharedMesh;
        Destroy(go);
        return mesh;
    }

    static Mesh CreateConeMesh(int segments)
    {
        var verts = new Vector3[segments + 2];
        var tris = new int[segments * 6];
        verts[0] = new Vector3(0f, 1f, 0f);
        verts[segments + 1] = Vector3.zero;

        for (int i = 0; i < segments; i++)
        {
            float angle = (i / (float)segments) * Mathf.PI * 2f;
            verts[i + 1] = new Vector3(Mathf.Cos(angle) * 0.5f, 0f, Mathf.Sin(angle) * 0.5f);
        }

        for (int i = 0; i < segments; i++)
        {
            int next = (i + 1) % segments;
            tris[i * 3] = 0;
            tris[i * 3 + 1] = next + 1;
            tris[i * 3 + 2] = i + 1;

            int baseIdx = segments * 3 + i * 3;
            tris[baseIdx] = segments + 1;
            tris[baseIdx + 1] = i + 1;
            tris[baseIdx + 2] = next + 1;
        }

        var mesh = new Mesh();
        mesh.name = "ProceduralCone";
        mesh.vertices = verts;
        mesh.triangles = tris;
        mesh.RecalculateNormals();
        mesh.RecalculateBounds();
        return mesh;
    }

    static Material MakeMatteMaterial(Material template, string hex)
    {
        var mat = new Material(template);
        mat.color = Tint(hex);
        if (mat.HasProperty("_Glossiness")) mat.SetFloat("_Glossiness", 0.06f);
        if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", 0.06f);
        if (mat.HasProperty("_Metallic")) mat.SetFloat("_Metallic", 0f);
        if (mat.HasProperty("_SpecularHighlights")) mat.SetFloat("_SpecularHighlights", 0f);
        return mat;
    }

    static GameObject CreateCombinedMeshObject(string name, Transform parent, List<CombineInstance> instances, Material baseMat, string hex, bool castShadows)
    {
        if (instances.Count == 0) return null;

        var combined = new Mesh();
        combined.name = name + "_Mesh";
        combined.CombineMeshes(instances.ToArray(), true, true);

        var go = new GameObject(name);
        go.transform.SetParent(parent);
        var mf = go.AddComponent<MeshFilter>();
        mf.sharedMesh = combined;

        var mr = go.AddComponent<MeshRenderer>();
        mr.sharedMaterial = MakeMatteMaterial(baseMat, hex);
        mr.shadowCastingMode = castShadows ? ShadowCastingMode.On : ShadowCastingMode.Off;
        return go;
    }
}
