using UnityEngine;

public enum BasketQuestStage
{
    NotStarted,
    Accepted,
    Recovered,
    Completed
}

public partial class Frontier
{
    public BasketQuestStage BasketQuest { get; private set; }
    public string SideQuestDialogue { get; private set; }
    public int ActiveSideNpc { get; private set; } = -1;
    public Vector3 BasketQuestPosition { get { return basket != null ? basket.position : BasketPosition; } }

    static readonly Vector3[] SideNpcPositions =
    {
        new Vector3(4.5f, 0f, -11f),
        new Vector3(7f, 0f, -14f),
        new Vector3(3f, 0f, -18f)
    };
    static readonly string[] SideNpcNames = { "米娅 · 居民", "阿青 · 采集者", "阿木 · 木匠" };
    static readonly Vector3 BasketPosition = new Vector3(8f, 0f, -19f);
    const float SideInteractionRange = 2.4f;
    readonly Transform[] sideNpcs = new Transform[3];
    Transform basket;
    Transform sideQuestRoot;
    string basketMessage;

    public Transform GetSideNpc(int index)
    {
        return index >= 0 && index < sideNpcs.Length ? sideNpcs[index] : null;
    }

    void SetupSideQuest()
    {
        sideQuestRoot = new GameObject("River neighbors and basket").transform;
        string[] models = { "Mage", "Hero", "Hero" };
        Color[] colors = { new Color(1f, .86f, .73f), new Color(.78f, .92f, .80f), new Color(.88f, .82f, .69f) };
        for (int i = 0; i < sideNpcs.Length; i++)
        {
            sideNpcs[i] = Model(models[i], SideNpcPositions[i], "a58768", 1.8f);
            sideNpcs[i].name = SideNpcNames[i];
            sideNpcs[i].SetParent(sideQuestRoot, true);
            sideNpcs[i].forward = Vector3.back;
            foreach (Renderer renderer in sideNpcs[i].GetComponentsInChildren<Renderer>(true))
            {
                MaterialPropertyBlock block = new MaterialPropertyBlock();
                block.SetColor("_Color", colors[i]);
                block.SetColor("_BaseColor", colors[i]);
                renderer.SetPropertyBlock(block);
            }
        }

        GameObject basketObject = new GameObject("河边采集篮");
        basket = basketObject.transform;
        basket.SetParent(sideQuestRoot, false);
        basket.position = BasketPosition;
        BasketPart("篮身", PrimitiveType.Cylinder, new Vector3(0f, .19f, 0f), new Vector3(.6f, .19f, .6f), "9c6e43");
        BasketPart("篮沿", PrimitiveType.Cylinder, new Vector3(0f, .36f, 0f), new Vector3(.68f, .04f, .68f), "c1955c");
        BasketPart("篮把左", PrimitiveType.Cube, new Vector3(-.2f, .51f, 0f), new Vector3(.06f, .3f, .06f), "805734");
        BasketPart("篮把右", PrimitiveType.Cube, new Vector3(.2f, .51f, 0f), new Vector3(.06f, .3f, .06f), "805734");
        BasketPart("篮把横梁", PrimitiveType.Cube, new Vector3(0f, .66f, 0f), new Vector3(.46f, .06f, .06f), "805734");
    }

    void BasketPart(string name, PrimitiveType type, Vector3 position, Vector3 size, string color)
    {
        Transform part = Block(name, basket.position + position, size, color);
        part.SetParent(basket, true);
        Collider collider = part.GetComponent<Collider>();
        if (collider != null) collider.enabled = false;
    }

    bool CanUseSideObject(Transform target)
    {
        return target != null && !rules.Combat && !rules.Lost && !complete &&
               Vector3.Distance(Position, target.position) <= SideInteractionRange;
    }

    public bool TalkToSideNpc(int index)
    {
        Transform npc = GetSideNpc(index);
        if (!CanUseSideObject(npc)) return false;
        basketMessage = null;
        ActiveSideNpc = index;
        if (index == 0)
        {
            switch (BasketQuest)
            {
                case BasketQuestStage.NotStarted:
                    SideQuestDialogue = "我把采集篮落在东南河边了。你能帮我取回来吗？";
                    break;
                case BasketQuestStage.Accepted:
                    SideQuestDialogue = "篮子在东南河边的西岸，辛苦你留意脚下。";
                    break;
                case BasketQuestStage.Recovered:
                    SideQuestDialogue = "是我的篮子！请把它交给我吧。";
                    break;
                default:
                    SideQuestDialogue = "篮子已经收好，谢谢你帮忙。";
                    break;
            }
        }
        else if (index == 1)
            SideQuestDialogue = "我见过一个篮子留在河边的西岸，就在桥南边。";
        else
            SideQuestDialogue = "新修的石桥通向对岸；沿南边小路走就能到河边。";
        return true;
    }

    public bool AcceptBasketQuest()
    {
        if (!CanUseSideObject(sideNpcs[0]) || ActiveSideNpc != 0 || BasketQuest != BasketQuestStage.NotStarted) return false;
        BasketQuest = BasketQuestStage.Accepted;
        SideQuestDialogue = "谢谢！篮子在东南河边的西岸，我会在这里等你。";
        return true;
    }

    public bool RecoverBasket()
    {
        if (BasketQuest != BasketQuestStage.Accepted || !CanUseSideObject(basket)) return false;
        BasketQuest = BasketQuestStage.Recovered;
        basket.gameObject.SetActive(false);
        ActiveSideNpc = -1;
        basketMessage = null;
        SideQuestDialogue = "找回了采集篮。回去交给米娅。";
        return true;
    }

    public bool DeliverBasketQuest()
    {
        if (!CanUseSideObject(sideNpcs[0]) || ActiveSideNpc != 0 || BasketQuest != BasketQuestStage.Recovered) return false;
        BasketQuest = BasketQuestStage.Completed;
        SideQuestDialogue = "谢谢你！篮子和里面的工具都平安回来了。支线完成。";
        return true;
    }

    int NearestSideInteraction()
    {
        if (rules.Combat || rules.Lost || complete) return -1;
        int nearest = -1;
        float distance = SideInteractionRange;
        for (int i = 0; i < sideNpcs.Length; i++)
        {
            if (sideNpcs[i] == null) continue;
            float candidate = Vector3.Distance(Position, sideNpcs[i].position);
            if (candidate <= distance) { distance = candidate; nearest = i; }
        }
        if (basket != null && basket.gameObject.activeSelf)
        {
            float candidate = Vector3.Distance(Position, basket.position);
            if (candidate <= distance) nearest = 3;
        }
        return nearest;
    }

    void UpdateSideQuestDialogue()
    {
        if (ActiveSideNpc >= 0 && !CanUseSideObject(GetSideNpc(ActiveSideNpc)))
            ActiveSideNpc = -1;
        if (!CanUseSideObject(basket)) basketMessage = null;
    }
}
