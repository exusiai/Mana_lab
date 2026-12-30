using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

public partial class Frontier
{
    readonly string[] powerLabels = {"一阶 (I)","二阶 (II)","三阶 (III)"};
    static readonly string[] PreferredCjkFonts =
    {
        "Microsoft YaHei UI",
        "Microsoft YaHei",
        "SimHei",
        "DengXian",
        "SimSun",
        "NSimSun",
        "PingFang SC",
        "Hiragino Sans GB",
        "Noto Sans CJK SC",
        "Source Han Sans SC",
        "WenQuanYi Micro Hei"
    };

    Font cjkFont;
    bool cjkFontChecked;
    bool uiReady;
    bool showHelp;

    Texture2D texCard, texCardDark, texPill, texTag, texBtn, texBtnHover, texBtnActive;
    Texture2D texAccent, texAccentHover, texDanger, texDangerHover, texGridOn;
    Texture2D texMinimap, texPlayerArrow, texMarkerMage, texMarkerCrystal, texMarkerEnemy, texMarkerAltar, texMarkerSideQuest;
    Texture2D texBarBg, texHpFill, texStamFill, texManaFill, texPipOn, texPipOff;
    Texture2D texCircleTeal, texCircleTealHover, texCircleGold, texCircleGoldHover, texCircleIndigo, texCircleIndigoHover;
    Texture2D texIconFire, texIconWind, texIconHeal, texIconLab, texIconSword, texIconTurn, texIconMana;

    GUIStyle cardStyle, darkCardStyle, pillStyle, tagStyle, titleStyle, subTitleStyle, hintStyle;
    GUIStyle logStyle, infoStyle, buttonStyle, accentButtonStyle, dangerButtonStyle, gridButtonStyle;
    GUIStyle topBtnStyle, barTextStyle, captionStyle, badgeStyle, modalTitleStyle, modalHintStyle;

    void LoadCjkFont()
    {
        if (cjkFontChecked) return;
        cjkFontChecked = true;

        var installed = Font.GetOSInstalledFontNames();
        var matched = new List<string>();
        if (installed != null && installed.Length > 0)
        {
            foreach (var candidate in PreferredCjkFonts)
            {
                for (int i = 0; i < installed.Length; i++)
                {
                    if (string.Equals(installed[i], candidate, StringComparison.OrdinalIgnoreCase))
                    {
                        matched.Add(installed[i]);
                        break;
                    }
                }
            }
        }

        if (matched.Count > 0)
            cjkFont = Font.CreateDynamicFontFromOSFont(matched.ToArray(), 16);
        else
        {
            Debug.LogWarning("未检测到推荐的系统简体中文字体（如 Microsoft YaHei / SimHei），将尝试使用回退字体，中文显示可能出现缺字。");
            cjkFont = Font.CreateDynamicFontFromOSFont(PreferredCjkFonts, 16);
        }

        if (cjkFont == null)
        {
            Debug.LogWarning("动态加载系统 CJK 字体失败，已回退到 Unity 内置默认字体。");
            cjkFont = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            if (cjkFont == null) cjkFont = Resources.GetBuiltinResource<Font>("Arial.ttf");
        }
    }

    static Texture2D MakeTex(int w, int h, Func<int, int, Color> pixel)
    {
        var tex = new Texture2D(w, h, TextureFormat.RGBA32, false)
        {
            filterMode = FilterMode.Bilinear,
            wrapMode = TextureWrapMode.Clamp
        };
        var buf = new Color[w * h];
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                buf[y * w + x] = pixel(x, y);
        tex.SetPixels(buf);
        tex.Apply();
        return tex;
    }

    static Texture2D MakeRoundedRect(int w, int h, int r, Color fill, Color border, float borderW = 1.5f)
    {
        return MakeTex(w, h, (x, y) =>
        {
            float dx = Mathf.Max(0, Mathf.Max(r - x, x - (w - 1 - r)));
            float dy = Mathf.Max(0, Mathf.Max(r - y, y - (h - 1 - r)));
            float dist = Mathf.Sqrt(dx * dx + dy * dy) - r;
            if (dist > 0.75f) return Color.clear;
            float aa = Mathf.Clamp01(0.75f - dist);
            bool isBorder = dist > -borderW;
            Color c = isBorder ? Color.Lerp(fill, border, Mathf.Clamp01((dist + borderW) * 1.4f)) : fill;
            c.a *= aa;
            return c;
        });
    }

    static Texture2D MakeGradientBar(Color left, Color right)
    {
        return MakeTex(64, 8, (x, y) =>
        {
            float t = x / 63f;
            float gloss = y >= 5 ? 0.16f : (y <= 1 ? -0.10f : 0f);
            Color c = Color.Lerp(left, right, t);
            return new Color(Mathf.Clamp01(c.r + gloss), Mathf.Clamp01(c.g + gloss), Mathf.Clamp01(c.b + gloss), c.a);
        });
    }

    static Texture2D MakeCircleButton(Color top, Color bottom, Color rim, Color innerRim)
    {
        const int s = 64;
        float half = (s - 1) * 0.5f;
        float outerR = half - 1.5f;
        return MakeTex(s, s, (x, y) =>
        {
            float dx = x - half, dy = y - half;
            float d = Mathf.Sqrt(dx * dx + dy * dy);
            if (d > outerR + 1f) return Color.clear;
            float aa = Mathf.Clamp01(outerR + 1f - d);
            Color c;
            if (d > outerR - 2.4f) c = rim;
            else if (d > outerR - 4.2f) c = innerRim;
            else
            {
                float v = (y / (float)(s - 1));
                c = Color.Lerp(bottom, top, v);
                float highlight = Mathf.Clamp01(1f - Mathf.Sqrt(dx * dx + (dy - outerR * 0.45f) * (dy - outerR * 0.45f)) / (outerR * 0.85f));
                c = Color.Lerp(c, Color.white, highlight * 0.16f);
            }
            c.a *= aa;
            return c;
        });
    }

    static Texture2D MakeDot(Color core, Color rim, bool diamond)
    {
        const int s = 18;
        float h = (s - 1) * 0.5f;
        return MakeTex(s, s, (x, y) =>
        {
            float dx = Mathf.Abs(x - h), dy = Mathf.Abs(y - h);
            float d = diamond ? (dx + dy) * 0.78f : Mathf.Sqrt(dx * dx + dy * dy);
            if (d > 6.8f) return Color.clear;
            float aa = Mathf.Clamp01(6.8f - d);
            Color c = d > 4.4f ? rim : core;
            c.a *= aa;
            return c;
        });
    }

    static Texture2D MakePlayerArrow()
    {
        const int s = 24;
        float h = (s - 1) * 0.5f;
        Color fill = Tint("fff7dc");
        Color rim = Tint("1d4a58");
        return MakeTex(s, s, (x, y) =>
        {
            float nx = (x - h) / h;
            float ny = (y - h) / h;
            // Pointing upward (+ny)
            bool inside = ny <= 0.78f && ny >= -0.58f && Mathf.Abs(nx) <= (0.78f - ny) * 0.48f && ny >= Mathf.Abs(nx) * 0.55f - 0.58f;
            if (!inside) return Color.clear;
            bool edge = ny > 0.62f || Mathf.Abs(nx) > (0.78f - ny) * 0.48f - 0.16f || ny < Mathf.Abs(nx) * 0.55f - 0.42f;
            return edge ? rim : fill;
        });
    }

    static Texture2D MakeMinimapTexture()
    {
        const int s = 128;
        float half = (s - 1) * 0.5f;
        float outerR = half - 1.5f;
        Color rimGold = Tint("d9b974");
        Color rimTeal = Tint("26586b");
        Color grass = Tint("315849");
        Color grassLight = Tint("3e6c57");
        Color hollow = Tint("27333e");
        Color shrine = Tint("475761");
        Color path = Tint("8a8572");
        Color water = Tint("2a525e");

        return MakeTex(s, s, (x, y) =>
        {
            float dx = x - half, dy = y - half;
            float d = Mathf.Sqrt(dx * dx + dy * dy);
            if (d > outerR + 1f) return Color.clear;
            float aa = Mathf.Clamp01(outerR + 1f - d);

            if (d > outerR - 2.6f)
            {
                Color r = rimGold;
                // Subtle north highlight
                if (dy > outerR * 0.72f && Mathf.Abs(dx) < 5f) r = Tint("fff0be");
                r.a *= aa;
                return r;
            }
            if (d > outerR - 4.6f)
            {
                Color r = rimTeal;
                r.a *= aa;
                return r;
            }

            float mapU = 0.5f + dx / (2f * half);
            float mapV = 0.5f + dy / (2f * half);
            float wx = WorldMinX + ((mapU - 0.12f) / 0.76f) * (WorldMaxX - WorldMinX);
            float wz = WorldMinZ + ((mapV - 0.12f) / 0.76f) * (WorldMaxZ - WorldMinZ);
            Color c = (Mathf.Sin(wx * 0.9f) * Mathf.Cos(wz * 0.7f) > 0.15f) ? grassLight : grass;

            if (wx < -4f) c = Color.Lerp(c, hollow, Mathf.Clamp01((-4f - wx) * 0.55f + 0.35f));
            if (wz >= 4f) c = Color.Lerp(c, shrine, Mathf.Clamp01((wz - 3.2f) * 0.45f));

            // Stone road running up the center
            float roadDist = Mathf.Abs(wx);
            if (roadDist < 1.55f && wz >= WorldMinZ && wz <= WorldMaxZ)
                c = Color.Lerp(c, path, Mathf.Clamp01(1.55f - roadDist));
            // Shrine circular plaza around altar (0, 11)
            float plazaDist = Mathf.Sqrt(wx * wx + (wz - 11f) * (wz - 11f));
            if (plazaDist < 3.2f)
                c = Color.Lerp(c, path, 0.55f);
            // Outer border subtle vignette
            if (wx < WorldMinX || wx > WorldMaxX || wz < WorldMinZ || wz > WorldMaxZ)
                c = Color.Lerp(c, water, 0.45f);

            // Subtle compass hairlines
            if ((Mathf.Abs(dx) < 0.7f || Mathf.Abs(dy) < 0.7f) && d > 12f)
                c = Color.Lerp(c, Tint("9ed5dd"), 0.14f);

            // Soft vignette near rim
            float vig = Mathf.Clamp01((d - (outerR - 18f)) / 18f);
            c = Color.Lerp(c, Tint("0c1c26"), vig * 0.45f);
            c.a = 0.92f * aa;
            return c;
        });
    }

    static Texture2D MakeIcon(int kind)
    {
        const int s = 48;
        float h = (s - 1) * 0.5f;
        return MakeTex(s, s, (x, y) =>
        {
            float nx = (x - h) / h;
            float ny = (y - h) / h;
            float r = Mathf.Sqrt(nx * nx + ny * ny);
            Color c = Color.clear;

            if (kind == 0) // Fireball
            {
                float flame = Mathf.Sqrt(nx * nx * 1.35f + (ny + 0.12f) * (ny + 0.12f));
                float tip = Mathf.Sqrt((nx - 0.10f * Mathf.Sin(ny * 4f)) * (nx - 0.10f * Mathf.Sin(ny * 4f)) * 2.4f + (ny - 0.30f) * (ny - 0.30f));
                float d = Mathf.Min(flame, tip);
                if (d < 0.62f)
                {
                    Color outer = Tint("ff6a2b");
                    Color inner = Tint("ffe894");
                    c = Color.Lerp(inner, outer, Mathf.Clamp01(d / 0.58f));
                    c.a = Mathf.Clamp01((0.62f - d) * 8f);
                }
            }
            else if (kind == 1) // Wind push
            {
                float a = Mathf.Atan2(ny, nx);
                float spiral1 = Mathf.Abs(r - (0.18f + 0.085f * (a + Mathf.PI)));
                float spiral2 = Mathf.Abs(r - (0.18f + 0.085f * ((a + Mathf.PI + Mathf.PI) % (2f * Mathf.PI))));
                float gust = Mathf.Min(spiral1, spiral2);
                if (r < 0.72f && r > 0.10f && gust < 0.095f)
                {
                    c = Color.Lerp(Tint("e9fbff"), Tint("69dcff"), r);
                    c.a = Mathf.Clamp01((0.095f - gust) * 16f);
                }
            }
            else if (kind == 2) // Life heal
            {
                float cross = Mathf.Min(Mathf.Max(Mathf.Abs(nx) - 0.16f, Mathf.Abs(ny) - 0.56f),
                                        Mathf.Max(Mathf.Abs(nx) - 0.56f, Mathf.Abs(ny) - 0.16f));
                float ring = Mathf.Abs(r - 0.64f) - 0.06f;
                float d = Mathf.Min(cross, ring);
                if (d < 0.04f)
                {
                    c = cross < ring ? Tint("9eff96") : Tint("d8ffe0");
                    c.a = Mathf.Clamp01((0.04f - d) * 18f);
                }
            }
            else if (kind == 3) // Spell Lab (arcane star + ring)
            {
                float ring = Mathf.Abs(r - 0.58f) - 0.055f;
                float star = Mathf.Min(Mathf.Abs(nx) + Mathf.Abs(ny) * 0.35f, Mathf.Abs(ny) + Mathf.Abs(nx) * 0.35f) - 0.22f;
                float d = Mathf.Min(ring, r < 0.62f ? star : 1f);
                if (d < 0.04f)
                {
                    c = Tint("ffe49a");
                    c.a = Mathf.Clamp01((0.04f - d) * 18f);
                }
            }
            else if (kind == 4) // Sword
            {
                float u = (nx + ny) * 0.7071f;
                float v = (-nx + ny) * 0.7071f;
                bool blade = u > -0.18f && u < 0.72f && Mathf.Abs(v) < Mathf.Lerp(0.11f, 0.01f, Mathf.Clamp01((u - 0.45f) / 0.28f));
                bool guard = Mathf.Abs(u + 0.18f) < 0.075f && Mathf.Abs(v) < 0.32f;
                bool grip = u <= -0.18f && u > -0.62f && Mathf.Abs(v) < 0.07f;
                if (blade) c = Color.Lerp(Tint("d8e6f0"), Color.white, Mathf.Clamp01(0.5f - v * 4f));
                else if (guard) c = Tint("f2c66d");
                else if (grip) c = Tint("8a5a3c");
            }
            else if (kind == 5) // End turn (hourglass / double chevron)
            {
                float c1 = Mathf.Abs((nx + 0.18f) - (-Mathf.Abs(ny) * 0.75f + 0.28f));
                float c2 = Mathf.Abs((nx - 0.18f) - (-Mathf.Abs(ny) * 0.75f + 0.28f));
                float d = Mathf.Min(c1, c2);
                if (Mathf.Abs(ny) < 0.48f && d < 0.10f)
                {
                    c = Tint("e8f4ff");
                    c.a = Mathf.Clamp01((0.10f - d) * 16f);
                }
            }
            else // 6: Mana crystal
            {
                float d = Mathf.Abs(nx) * 1.45f + Mathf.Abs(ny);
                if (d < 0.76f)
                {
                    c = nx < 0 ? Tint("8ef9ff") : Tint("38c8e8");
                    if (d < 0.36f) c = Color.Lerp(c, Color.white, 0.45f);
                    c.a = Mathf.Clamp01((0.76f - d) * 12f);
                }
            }
            return c;
        });
    }

    void EnsureUiStyles()
    {
        LoadCjkFont();
        if (cjkFont != null && GUI.skin.font != cjkFont) GUI.skin.font = cjkFont;
        if (uiReady) return;
        uiReady = true;

        Color bgSlate = Tint("10222f"); bgSlate.a = 0.84f;
        Color bgDark = Tint("0b1822"); bgDark.a = 0.93f;
        Color bgPill = Tint("102533"); bgPill.a = 0.78f;
        Color rimTeal = Tint("4e9aa8"); rimTeal.a = 0.72f;
        Color rimGold = Tint("dfc07a"); rimGold.a = 0.88f;

        texCard = MakeRoundedRect(32, 32, 7, bgSlate, rimTeal, 1.4f);
        texCardDark = MakeRoundedRect(32, 32, 8, bgDark, rimGold, 1.8f);
        texPill = MakeRoundedRect(32, 28, 12, bgPill, rimTeal, 1.3f);
        texTag = MakeRoundedRect(32, 24, 9, bgDark, rimGold, 1.2f);

        Color bNorm = Tint("193a4d"); bNorm.a = 0.90f;
        Color bHov = Tint("24526b"); bHov.a = 0.95f;
        Color bAct = Tint("122c3b"); bAct.a = 0.98f;
        Color aNorm = Tint("7e5820"); aNorm.a = 0.94f;
        Color aHov = Tint("9e702a"); aHov.a = 0.98f;
        Color dNorm = Tint("6f2636"); dNorm.a = 0.94f;
        Color dHov = Tint("8e3247"); dHov.a = 0.98f;
        Color gOn = Tint("2b677e"); gOn.a = 0.96f;

        texBtn = MakeRoundedRect(32, 28, 6, bNorm, rimTeal, 1.2f);
        texBtnHover = MakeRoundedRect(32, 28, 6, bHov, rimGold, 1.4f);
        texBtnActive = MakeRoundedRect(32, 28, 6, bAct, rimGold, 1.4f);
        texAccent = MakeRoundedRect(32, 28, 6, aNorm, rimGold, 1.4f);
        texAccentHover = MakeRoundedRect(32, 28, 6, aHov, Tint("fff0be"), 1.5f);
        texDanger = MakeRoundedRect(32, 28, 6, dNorm, Tint("e58898"), 1.3f);
        texDangerHover = MakeRoundedRect(32, 28, 6, dHov, Tint("ffb8c4"), 1.4f);
        texGridOn = MakeRoundedRect(32, 28, 6, gOn, rimGold, 1.5f);

        texMinimap = MakeMinimapTexture();
        texPlayerArrow = MakePlayerArrow();
        texMarkerMage = MakeDot(Tint("a3a8ff"), Tint("1c2440"), false);
        texMarkerCrystal = MakeDot(Tint("66f7ff"), Tint("123845"), true);
        texMarkerEnemy = MakeDot(Tint("ff546e"), Tint("40121b"), false);
        texMarkerAltar = MakeDot(Tint("ffe082"), Tint("4d3812"), true);
        texMarkerSideQuest = MakeDot(Tint("ff86d9"), Tint("441b3c"), false);

        Color barBack = Tint("09141d"); barBack.a = 0.82f;
        texBarBg = MakeRoundedRect(32, 12, 5, barBack, Tint("355e6e"), 1.1f);
        texHpFill = MakeGradientBar(Tint("46b86a"), Tint("8ef29b"));
        texStamFill = MakeGradientBar(Tint("2d88d4"), Tint("7ad7ff"));
        texManaFill = MakeGradientBar(Tint("24a6b8"), Tint("8cf7ff"));
        texPipOn = MakeDot(Tint("ffe082"), Tint("614718"), true);
        texPipOff = MakeDot(Tint("203846"), Tint("10202b"), true);

        texCircleTeal = MakeCircleButton(Tint("26586e"), Tint("143140"), rimGold, Tint("69b8c7"));
        texCircleTealHover = MakeCircleButton(Tint("33738f"), Tint("1c4457"), Tint("fff0be"), Tint("9ce4f0"));
        texCircleGold = MakeCircleButton(Tint("9e7029"), Tint("5e3e12"), Tint("ffe6a3"), Tint("d69d40"));
        texCircleGoldHover = MakeCircleButton(Tint("be8a36"), Tint("765018"), Color.white, Tint("ffd77a"));
        texCircleIndigo = MakeCircleButton(Tint("364675"), Tint("1c2542"), rimGold, Tint("7f94cc"));
        texCircleIndigoHover = MakeCircleButton(Tint("475c96"), Tint("27345c"), Tint("fff0be"), Tint("a5b8eb"));

        texIconFire = MakeIcon(0);
        texIconWind = MakeIcon(1);
        texIconHeal = MakeIcon(2);
        texIconLab = MakeIcon(3);
        texIconSword = MakeIcon(4);
        texIconTurn = MakeIcon(5);
        texIconMana = MakeIcon(6);

        Color cream = Tint("fff4da");
        Color gold = Tint("ffd988");
        Color cyan = Tint("bce2ec");
        Color whiteSoft = Tint("eff7f9");

        cardStyle = new GUIStyle(GUI.skin.box)
        {
            font = cjkFont,
            border = new RectOffset(8, 8, 8, 8),
            padding = new RectOffset(12, 12, 10, 10)
        };
        cardStyle.normal.background = texCard;
        cardStyle.normal.textColor = cream;

        darkCardStyle = new GUIStyle(cardStyle);
        darkCardStyle.normal.background = texCardDark;

        pillStyle = new GUIStyle(GUI.skin.box)
        {
            font = cjkFont,
            border = new RectOffset(12, 12, 10, 10),
            padding = new RectOffset(10, 10, 4, 4)
        };
        pillStyle.normal.background = texPill;
        pillStyle.normal.textColor = cream;

        tagStyle = new GUIStyle(GUI.skin.box)
        {
            font = cjkFont,
            fontSize = 12,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = false,
            border = new RectOffset(9, 9, 8, 8),
            padding = new RectOffset(10, 10, 3, 3)
        };
        tagStyle.normal.background = texTag;
        tagStyle.normal.textColor = cream;

        titleStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 14,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleLeft,
            wordWrap = false
        };
        titleStyle.normal.textColor = gold;

        subTitleStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 12,
            alignment = TextAnchor.MiddleLeft,
            wordWrap = true
        };
        subTitleStyle.normal.textColor = whiteSoft;

        hintStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 12,
            alignment = TextAnchor.MiddleLeft,
            wordWrap = true
        };
        hintStyle.normal.textColor = cyan;

        logStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 12,
            alignment = TextAnchor.UpperLeft,
            wordWrap = true,
            clipping = TextClipping.Clip
        };
        logStyle.normal.textColor = whiteSoft;

        infoStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 13,
            alignment = TextAnchor.UpperLeft,
            wordWrap = true,
            clipping = TextClipping.Clip
        };
        infoStyle.normal.textColor = cream;

        buttonStyle = new GUIStyle(GUI.skin.button)
        {
            font = cjkFont,
            fontSize = 13,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = false,
            border = new RectOffset(7, 7, 7, 7),
            padding = new RectOffset(8, 8, 4, 4)
        };
        buttonStyle.normal.background = texBtn;
        buttonStyle.hover.background = texBtnHover;
        buttonStyle.active.background = texBtnActive;
        buttonStyle.normal.textColor = cream;
        buttonStyle.hover.textColor = Color.white;
        buttonStyle.active.textColor = gold;

        topBtnStyle = new GUIStyle(buttonStyle)
        {
            fontSize = 12,
            padding = new RectOffset(6, 6, 3, 3)
        };

        accentButtonStyle = new GUIStyle(buttonStyle);
        accentButtonStyle.fontStyle = FontStyle.Bold;
        accentButtonStyle.normal.background = texAccent;
        accentButtonStyle.hover.background = texAccentHover;
        accentButtonStyle.active.background = texAccent;

        dangerButtonStyle = new GUIStyle(buttonStyle);
        dangerButtonStyle.normal.background = texDanger;
        dangerButtonStyle.hover.background = texDangerHover;
        dangerButtonStyle.active.background = texDanger;

        gridButtonStyle = new GUIStyle(buttonStyle);
        gridButtonStyle.onNormal.background = texGridOn;
        gridButtonStyle.onHover.background = texGridOn;
        gridButtonStyle.onActive.background = texGridOn;
        gridButtonStyle.onNormal.textColor = gold;
        gridButtonStyle.onHover.textColor = gold;
        gridButtonStyle.onActive.textColor = gold;

        barTextStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 12,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = false
        };
        barTextStyle.normal.textColor = Color.white;

        captionStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 12,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = false
        };
        captionStyle.normal.textColor = cream;

        badgeStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 10,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = false
        };
        badgeStyle.normal.textColor = gold;

        modalTitleStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 20,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = true
        };
        modalTitleStyle.normal.textColor = gold;

        modalHintStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 14,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = true
        };
        modalHintStyle.normal.textColor = cyan;
    }

    // Shared layout rects so OnGUI and click-blocking match 1:1
    Rect MinimapRect() => new Rect(16, 14, 114, 114);
    Rect ObjectiveRect() => new Rect(138, 18, 290, rules.Combat ? 74 : 58);
    Rect SideQuestHintRect() => new Rect(138, rules.Combat ? 98 : 82, 290, 40);
    Rect TopRightRect(float w) => new Rect(w - 372, 14, 356, 36);
    Rect HelpCardRect(float w) => new Rect(w - 308, 56, 292, 126);
    Rect LabRect(float w) => new Rect(w - 356, 60, 340, 326);
    Rect LogRect(float h) => new Rect(16, h - 104, 316, 88);
    Rect BarsRect(float w, float h) => new Rect(w * 0.5f - 166, h - (rules.Combat ? 78 : 56), 332, rules.Combat ? 64 : 44);
    Rect ActionClusterRect(float w, float h) => rules.Combat
        ? new Rect(w - 284, h - 122, 268, 108)
        : new Rect(w - 164, h - 122, 148, 108);
    Rect ContextCardRect(float w, float h) => new Rect(w * 0.5f - 210, h - 196, 420, 80);
    Rect ContextBtnsRect(float w, float h) => new Rect(w * 0.5f - 126, h - 110, 252, 32);

    bool IsUiBlocking(Vector2 mouse)
    {
        float w = Screen.width / Scale, h = Screen.height / Scale;
        if (MinimapRect().Contains(mouse)) return true;
        if (ObjectiveRect().Contains(mouse)) return true;
        if (SideQuestHintRect().Contains(mouse)) return true;
        if (TopRightRect(w).Contains(mouse)) return true;
        if (showHelp && HelpCardRect(w).Contains(mouse)) return true;
        if (lab && LabRect(w).Contains(mouse)) return true;
        if (LogRect(h).Contains(mouse)) return true;
        if (BarsRect(w, h).Contains(mouse)) return true;
        if (ActionClusterRect(w, h).Contains(mouse)) return true;

        bool hasContextBtn = Near(mage) || (Near(crystal) && !rules.Broken && !rules.Lost) || (Near(altar) && rules.Won);
        if (hasContextBtn && ContextBtnsRect(w, h).Contains(mouse)) return true;
        bool hasContextCard = (Near(mage) && dialogue) || (Near(crystal) && !rules.Broken && !rules.Lost);
        if (hasContextCard && ContextCardRect(w, h).Contains(mouse)) return true;
        if (SideContextAvailable() && (ContextBtnsRect(w, h).Contains(mouse) ||
            ((ActiveSideNpc >= 0 || !string.IsNullOrEmpty(basketMessage)) &&
             ContextCardRect(w, h).Contains(mouse)))) return true;
        return false;
    }

    void DrawShadowLabel(Rect r, string text, GUIStyle style)
    {
        Color old = GUI.contentColor;
        GUI.contentColor = new Color(0, 0, 0, 0.72f);
        GUI.Label(new Rect(r.x + 1, r.y + 1, r.width, r.height), text, style);
        GUI.contentColor = old;
        GUI.Label(r, text, style);
    }

    void DrawMinimap()
    {
        Rect mr = MinimapRect();
        GUI.DrawTexture(mr, texMinimap);

        void Marker(Transform t, Texture2D dot)
        {
            if (!t || !t.gameObject.activeSelf) return;
            float u = MinimapU(t.position.x);
            float v = MinimapV(t.position.z);
            float px = mr.x + u * mr.width - 7f;
            float py = mr.y + (1f - v) * mr.height - 7f;
            GUI.DrawTexture(new Rect(px, py, 14, 14), dot);
        }

        Marker(mage, texMarkerMage);
        if (!rules.Broken)
        {
            Color prev = GUI.color;
            if (rules.Sealed) GUI.color = new Color(0.65f, 0.85f, 0.9f, 0.65f);
            Marker(crystal, texMarkerCrystal);
            GUI.color = prev;
        }
        if (!rules.Won) Marker(enemy, texMarkerEnemy);
        Marker(altar, texMarkerAltar);
        if (BasketQuest != BasketQuestStage.Completed)
            Marker(BasketQuest == BasketQuestStage.Accepted ? basket : sideNpcs[0], texMarkerSideQuest);

        // Player directional arrow
        float hu = MinimapU(Position.x);
        float hv = MinimapV(Position.z);
        Vector2 pivot = new Vector2(mr.x + hu * mr.width, mr.y + (1f - hv) * mr.height);
        float angle = Mathf.Atan2(hero.forward.x, hero.forward.z) * Mathf.Rad2Deg;
        Matrix4x4 saved = GUI.matrix;
        GUIUtility.RotateAroundPivot(angle, pivot);
        GUI.DrawTexture(new Rect(pivot.x - 10, pivot.y - 10, 20, 20), texPlayerArrow);
        GUI.matrix = saved;
    }

    static float MinimapU(float x)
    {
        return Mathf.Lerp(0.12f, 0.88f, Mathf.InverseLerp(WorldMinX, WorldMaxX, x));
    }

    static float MinimapV(float z)
    {
        return Mathf.Lerp(0.12f, 0.88f, Mathf.InverseLerp(WorldMinZ, WorldMaxZ, z));
    }

    void DrawObjective()
    {
        Rect r = ObjectiveRect();
        GUI.Box(r, "", cardStyle);
        GUI.Label(new Rect(r.x + 12, r.y + 6, r.width - 24, 22), $"低语魔力遗迹 · {region}", titleStyle);
        string line = rules.Combat
            ? $"战斗中 · 守卫距离 {Distance(enemy):0.0} 米\n先攻：{rules.Order}"
            : rules.Won
                ? "目标：前往大门后的祭坛激活圣殿"
                : "目标：沿石板路前行，与凪交谈或探查魔晶";
        GUI.Label(new Rect(r.x + 12, r.y + 28, r.width - 24, r.height - 32), line, subTitleStyle);
    }

    void DrawSideQuestHint()
    {
        Rect r = SideQuestHintRect();
        GUI.Box(r, "", cardStyle);
        string text;
        switch (BasketQuest)
        {
            case BasketQuestStage.NotStarted: text = "支线：东南居民求助 · 地图粉色圆点"; break;
            case BasketQuestStage.Accepted: text = "支线：前往河边取篮 · 地图粉色圆点"; break;
            case BasketQuestStage.Recovered: text = "支线：交还米娅篮子 · 地图粉色圆点"; break;
            default: text = "支线：河边采集篮 · 已完成"; break;
        }
        GUI.Label(new Rect(r.x + 10, r.y + 6, r.width - 20, r.height - 12), text, subTitleStyle);
    }

    bool SideContextAvailable()
    {
        if (Near(mage) || (Near(crystal) && !rules.Broken && !rules.Lost) || (Near(altar) && rules.Won))
            return false;
        return NearestSideInteraction() >= 0;
    }

    void DrawSideContext(float w, float h)
    {
        if (!SideContextAvailable()) return;
        int target = NearestSideInteraction();
        Rect btns = ContextBtnsRect(w, h);
        Rect card = ContextCardRect(w, h);
        if (target == 3)
        {
            string label = BasketQuest == BasketQuestStage.Accepted ? "拾取采集篮" : "查看采集篮";
            if (GUI.Button(new Rect(btns.x, btns.y, btns.width, 30), label, accentButtonStyle))
            {
                if (!RecoverBasket()) basketMessage = "这是河边的采集篮。先向居民了解情况。";
            }
            if (!string.IsNullOrEmpty(basketMessage))
            {
                GUI.Box(card, "", darkCardStyle);
                GUI.Label(new Rect(card.x + 14, card.y + 7, card.width - 28, 20), "河边采集篮", titleStyle);
                GUI.Label(new Rect(card.x + 14, card.y + 28, card.width - 28, 46), basketMessage, infoStyle);
            }
            return;
        }

        if (GUI.Button(new Rect(btns.x, btns.y, 122, 30),
            ActiveSideNpc == target ? "结束交谈" : "交谈", accentButtonStyle))
        {
            if (ActiveSideNpc == target) ActiveSideNpc = -1;
            else TalkToSideNpc(target);
        }
        if (ActiveSideNpc != target) return;

        if (target == 0 && BasketQuest == BasketQuestStage.NotStarted &&
            GUI.Button(new Rect(btns.x + 130, btns.y, 122, 30), "接取寻篮委托", accentButtonStyle))
            AcceptBasketQuest();
        if (target == 0 && BasketQuest == BasketQuestStage.Recovered &&
            GUI.Button(new Rect(btns.x + 130, btns.y, 122, 30), "交还采集篮", accentButtonStyle))
            DeliverBasketQuest();
        GUI.Box(card, "", darkCardStyle);
        GUI.Label(new Rect(card.x + 14, card.y + 7, card.width - 28, 20), SideNpcNames[target], titleStyle);
        GUI.Label(new Rect(card.x + 14, card.y + 28, card.width - 28, 46), SideQuestDialogue, infoStyle);
    }

    void DrawTopRight(float w)
    {
        Rect tr = TopRightRect(w);
        // Compact mana pill
        Rect manaRect = new Rect(tr.x, tr.y, 146, 34);
        GUI.Box(manaRect, "", pillStyle);
        GUI.DrawTexture(new Rect(manaRect.x + 8, manaRect.y + 6, 22, 22), texIconMana);
        GUI.Label(new Rect(manaRect.x + 32, manaRect.y + 3, 108, 18), $"魔力浓度 {rules.Density:0.0}", titleStyle);
        Rect mBar = new Rect(manaRect.x + 34, manaRect.y + 23, 98, 5);
        GUI.DrawTexture(mBar, texBarBg);
        float fill = Mathf.Clamp01(rules.Density / 10f);
        if (fill > 0.01f) GUI.DrawTexture(new Rect(mBar.x + 1, mBar.y + 1, (mBar.width - 2) * fill, mBar.height - 2), texManaFill);

        // Compact functional teal/gold controls
        float bx = manaRect.xMax + 8;
        if (GUI.Button(new Rect(bx, tr.y + 2, 54, 30), tactical ? "俯视" : "视角", topBtnStyle)) ToggleView();
        if (GUI.Button(new Rect(bx + 58, tr.y + 2, 54, 30), "工坊", lab ? accentButtonStyle : topBtnStyle))
        {
            lab = !lab;
            if (lab) showHelp = false;
        }
        if (GUI.Button(new Rect(bx + 116, tr.y + 2, 42, 30), "重开", topBtnStyle)) SceneManager.LoadScene(0);
        if (GUI.Button(new Rect(bx + 162, tr.y + 2, 40, 30), "按键", showHelp ? accentButtonStyle : topBtnStyle))
        {
            showHelp = !showHelp;
            if (showHelp) lab = false;
        }

        if (showHelp)
        {
            Rect hr = HelpCardRect(w);
            GUI.Box(hr, "", darkCardStyle);
            GUI.Label(new Rect(hr.x + 12, hr.y + 8, hr.width - 24, 20), "操作按键说明", titleStyle);
            GUI.Label(new Rect(hr.x + 12, hr.y + 30, hr.width - 24, 88),
                "左键：移动至目标点\nQ / E：旋转视角    滚轮：缩放\nV：切换战术视角    Tab：术式工坊\nSpace：结束回合    R：重新开始",
                hintStyle);
        }
    }

    void DrawBottomBars(float w, float h)
    {
        Rect br = BarsRect(w, h);
        float barX = br.x + 6;
        float barW = br.width - 12;
        float y = br.y;

        if (rules.Combat)
        {
            // AP pips + movement left
            DrawShadowLabel(new Rect(barX, y, 54, 18), "行动点", hintStyle);
            for (int i = 0; i < rules.BaseMaxAP; i++)
                GUI.DrawTexture(new Rect(barX + 52 + i * 16, y + 2, 14, 14), i < rules.AP ? texPipOn : texPipOff);
            DrawShadowLabel(new Rect(barX + 112, y, barW - 112, 18), $"剩余移动 {rules.MoveLeft:0.0} 米", hintStyle);
            y += 22;
        }

        // Thin emerald HP bar
        Rect hpBg = new Rect(barX, y + 2, barW, 14);
        GUI.DrawTexture(hpBg, texBarBg);
        float hpRatio = Mathf.Clamp01(rules.HP / (float)Mathf.Max(1, rules.BaseMaxHP));
        if (hpRatio > 0.005f)
            GUI.DrawTexture(new Rect(hpBg.x + 2, hpBg.y + 2, (hpBg.width - 4) * hpRatio, hpBg.height - 4), texHpFill);
        DrawShadowLabel(new Rect(hpBg.x, hpBg.y - 2, hpBg.width, 18), $"生命  {rules.HP} / {rules.BaseMaxHP}", barTextStyle);

        // Thin azure stamina bar
        Rect stBg = new Rect(barX + 14, y + 22, barW - 28, 12);
        GUI.DrawTexture(stBg, texBarBg);
        float stRatio = Mathf.Clamp01(rules.Stamina / (float)Mathf.Max(1, rules.BaseMaxStamina));
        if (stRatio > 0.005f)
            GUI.DrawTexture(new Rect(stBg.x + 2, stBg.y + 2, (stBg.width - 4) * stRatio, stBg.height - 4), texStamFill);
        DrawShadowLabel(new Rect(stBg.x, stBg.y - 3, stBg.width, 18), $"精力  {rules.Stamina} / {rules.BaseMaxStamina}", barTextStyle);
    }

    bool DrawCircleAction(Rect r, Texture2D bg, Texture2D bgHover, Texture2D icon, string caption, string badge)
    {
        bool hover = r.Contains(Event.current.mousePosition);
        GUI.DrawTexture(r, hover ? bgHover : bg);
        float pad = r.width * 0.21f;
        GUI.DrawTexture(new Rect(r.x + pad, r.y + pad, r.width - pad * 2f, r.height - pad * 2f), icon);
        if (!string.IsNullOrEmpty(badge))
        {
            float bw = Mathf.Max(30f, badge.Length * 7.5f + 10f);
            Rect bRect = new Rect(r.xMax - bw + 4f, r.y - 4, bw, 16);
            GUI.Box(bRect, "", pillStyle);
            GUI.Label(bRect, badge, badgeStyle);
        }
        DrawShadowLabel(new Rect(r.x - 6, r.yMax + 1, r.width + 12, 18), caption, captionStyle);
        return GUI.Button(r, GUIContent.none, GUIStyle.none);
    }

    void DrawActionCluster(float w, float h)
    {
        Texture2D spellIcon = principle == 0 ? texIconFire : principle == 1 ? texIconWind : texIconHeal;

        // Primary Cast button (bottom-right anchor)
        Rect castRect = new Rect(w - 86, h - 102, 66, 66);
        if (!rules.Lost && !complete && DrawCircleAction(castRect, texCircleGold, texCircleGoldHover, spellIcon, "施法", $"{power}阶"))
            Cast();

        // Spell Lab button (left of Cast)
        Rect labRect = new Rect(w - 154, h - 90, 54, 54);
        if (DrawCircleAction(labRect, lab ? texCircleGold : texCircleTeal, lab ? texCircleGoldHover : texCircleTealHover, texIconLab, "工坊", "Tab"))
        {
            lab = !lab;
            if (lab) showHelp = false;
        }

        if (rules.Combat)
        {
            // Sword attack button
            Rect swordRect = new Rect(w - 216, h - 90, 54, 54);
            if (DrawCircleAction(swordRect, texCircleTeal, texCircleTealHover, texIconSword, "挥剑", ""))
            {
                int ap = rules.AP;
                rules.Attack(Distance(enemy));
                if (ap != rules.AP) Pulse(enemy.position, "ffce71");
                enemy.gameObject.SetActive(!rules.Won);
            }

            // End Turn button
            Rect turnRect = new Rect(w - 278, h - 90, 54, 54);
            if (DrawCircleAction(turnRect, texCircleIndigo, texCircleIndigoHover, texIconTurn, "结束", "Space"))
                EnemyTurn();
        }
    }

    void DrawLog(float h)
    {
        Rect lr = LogRect(h);
        GUI.Box(lr, "", cardStyle);
        GUI.Label(new Rect(lr.x + 10, lr.y + 7, lr.width - 20, lr.height - 14), rules.Log, logStyle);
    }

    void DrawContext(float w, float h)
    {
        Rect btns = ContextBtnsRect(w, h);
        Rect card = ContextCardRect(w, h);

        if (Near(mage))
        {
            if (GUI.Button(new Rect(w * 0.5f - 68, btns.y, 136, 30), dialogue ? "结束交谈" : "与凪交谈", accentButtonStyle))
                dialogue = !dialogue;
            if (dialogue)
            {
                GUI.Box(card, "", darkCardStyle);
                GUI.Label(new Rect(card.x + 14, card.y + 7, card.width - 28, 20), "凪 · 野外学者", titleStyle);
                GUI.Label(new Rect(card.x + 14, card.y + 28, card.width - 28, 46),
                    "大门旁的魔晶封存着一缕借来的晨曦。靠近守卫时解封它，就能唤出更强的火球；但若击碎它，逸散出的只是狂暴的原始魔力，而非火焰。",
                    infoStyle);
            }
        }

        if (Near(crystal) && !rules.Broken && !rules.Lost)
        {
            GUI.Box(card, "", darkCardStyle);
            GUI.Label(new Rect(card.x + 14, card.y + 7, card.width - 28, 20),
                $"遗迹魔晶  ·  储量 {rules.Stored:0.0} / {rules.CrystalCapacity:0.0}", titleStyle);
            GUI.Label(new Rect(card.x + 14, card.y + 28, card.width - 28, 46),
                $"纯度 {rules.Purity:P0}  |  硬度 {rules.Hardness:0.#}\n解封可与环境交换魔力；击碎将瞬间释放全部储量。",
                infoStyle);
            if (GUI.Button(new Rect(w * 0.5f - 118, btns.y, 112, 30), rules.Sealed ? "解封魔晶" : "封印魔晶", accentButtonStyle))
            {
                rules.Toggle();
                Pulse(crystal.position, "64efff");
            }
            if (GUI.Button(new Rect(w * 0.5f + 6, btns.y, 112, 30), "击碎魔晶", dangerButtonStyle))
                Release();
        }

        if (Near(altar) && rules.Won)
        {
            if (GUI.Button(new Rect(w * 0.5f - 74, btns.y, 148, 30), "激活圣殿祭坛", accentButtonStyle))
                Activate();
        }
    }

    void DrawSpellLab(float w)
    {
        if (!lab) return;
        Rect lr = LabRect(w);
        GUILayout.BeginArea(lr, darkCardStyle);
        GUILayout.Label("术式工坊  /  环境魔力场", titleStyle);
        GUILayout.Space(6);
        principle = GUILayout.SelectionGrid(principle, recipes, 1, gridButtonStyle, GUILayout.Height(96));
        GUILayout.Space(6);
        power = 1 + GUILayout.SelectionGrid(power - 1, powerLabels, 3, gridButtonStyle, GUILayout.Height(32));
        GUILayout.Space(6);
        GUILayout.Label(principle == 2 ? "目标：自身  /  瞬发" : $"目标：遗迹守卫  /  射程 {rules.CastRange:0.#} 米  /  单体  /  瞬发", hintStyle);
        GUILayout.Label(rules.Preview(principle, power), infoStyle, GUILayout.Height(62));
        if (GUILayout.Button("保留当前术式", accentButtonStyle, GUILayout.Height(30))) lab = false;
        GUILayout.EndArea();
    }

    void DrawOutcome(float w, float h)
    {
        if (!rules.Lost && !complete) return;
        var boxRect = new Rect(w * 0.5f - 230, h * 0.5f - 58, 460, 116);
        GUI.Box(boxRect, "", darkCardStyle);
        GUI.Label(new Rect(boxRect.x + 16, boxRect.y + 22, boxRect.width - 32, 36),
            complete ? "圣殿已苏醒  ·  试玩完成" : "遗迹守卫获胜", modalTitleStyle);
        GUI.Label(new Rect(boxRect.x + 16, boxRect.y + 66, boxRect.width - 32, 28),
            complete ? "按 R 键返回森林重新体验" : "按 R 键重新挑战", modalHintStyle);
    }

    void DrawHud()
    {
        EnsureUiStyles();
        float w = Screen.width / Scale, h = Screen.height / Scale;
        GUI.matrix = Matrix4x4.Scale(new Vector3(Scale, Scale, 1));
        GUI.backgroundColor = Color.white;
        GUI.contentColor = Color.white;

        if (!rules.Won) Tag(enemy, $"遗迹守卫  {rules.EnemyHP} 生命", 2.3f);
        if (!rules.Broken && Distance(crystal) <= rules.Perception * 10)
            Tag(crystal, rules.Sealed ? "封印魔晶" : "解封魔晶", 1.9f);
        Tag(mage, "凪 · 野外学者", 2.1f);
        Tag(altar, rules.Won ? "激活祭坛" : "封印祭坛", 2.2f);
        for (int i = 0; i < sideNpcs.Length; i++)
            if (sideNpcs[i] != null) Tag(sideNpcs[i], SideNpcNames[i], 2.1f);
        if (basket != null && basket.gameObject.activeSelf) Tag(basket, "河边采集篮", .8f);

        DrawMinimap();
        DrawObjective();
        DrawSideQuestHint();
        DrawTopRight(w);
        DrawLog(h);
        DrawBottomBars(w, h);
        DrawActionCluster(w, h);
        DrawContext(w, h);
        DrawSideContext(w, h);
        DrawSpellLab(w);
        DrawOutcome(w, h);
    }
}
