#if UNITY_EDITOR
using UnityEngine;

public partial class Frontier
{
    public void CheckJourney()
    {
        foreach (var model in new[]{hero,mage,enemy,crystal,altar})
        {
            var mesh = model.GetComponentInChildren<MeshFilter>();
            if (!mesh || mesh.sharedMesh.vertexCount < 40)
                throw new System.Exception("Missing FBX: "+model.name);
        }
        CheckExpandedNavigationBounds();
        CheckSideQuestStart();
        Navigate(new Vector3(1,0,-1));
        for (int i=0; i<100 && !rules.Combat; i++) Advance(.02f);
        if (!rules.Combat || !Near(crystal)) throw new System.Exception("Gate encounter not reached");
        if (BasketQuest != BasketQuestStage.Accepted || TalkToSideNpc(0) ||
            AcceptBasketQuest() || RecoverBasket() || DeliverBasketQuest())
            throw new System.Exception("Basket quest changed or was usable during combat");
        Sense(.1f);
        power = 3;
        Cast();
        if (rules.EnemyHP != 30) throw new System.Exception("Sealed field allowed high power");
        rules.Toggle();
        Sense(.1f);
        Cast();
        if (rules.EnemyHP >= 30) throw new System.Exception("Open field did not unlock high power: "+rules.Log);
        int hp = rules.EnemyHP;
        Release();
        if (rules.EnemyHP != hp || rules.Stored != 0) throw new System.Exception("Release caused damage or retained charge");
        Cast();
        if (!rules.Won)
        {
            EnemyTurn();
            power = 1;
            Cast();
        }
        if (!rules.Won) throw new System.Exception("Warden survived: "+rules.Log);
        CheckSideQuestFinish();
        Navigate(altar.position);
        Advance(3);
        Activate();
        if (!complete) throw new System.Exception("Shrine not activated");
        if (BasketQuest != BasketQuestStage.Completed || TalkToSideNpc(0) ||
            AcceptBasketQuest() || RecoverBasket() || DeliverBasketQuest())
            throw new System.Exception("Basket quest changed or was usable after shrine completion");
    }

    void CheckSideQuestStart()
    {
        if (BasketQuest != BasketQuestStage.NotStarted || TalkToSideNpc(-1) || TalkToSideNpc(3) || TalkToSideNpc(0) ||
            AcceptBasketQuest() || RecoverBasket() || DeliverBasketQuest())
            throw new System.Exception("Side quest accepted a remote or out-of-order action");

        WalkToSideTestPoint(BasketQuestPosition);
        if (RecoverBasket() || BasketQuest != BasketQuestStage.NotStarted)
            throw new System.Exception("Basket could be taken before accepting the quest");

        for (int i = 0; i < 3; i++)
        {
            Transform npc = GetSideNpc(i);
            if (!npc || !npc.GetComponentInChildren<Renderer>())
                throw new System.Exception("Missing side quest NPC " + i);
            WalkToSideTestPoint(npc.position);
            if (!TalkToSideNpc(i) || string.IsNullOrEmpty(SideQuestDialogue))
                throw new System.Exception("NPC dialogue did not open: " + i);
            if (i == 0 && (!AcceptBasketQuest() || AcceptBasketQuest()))
                throw new System.Exception("Basket quest acceptance failed or repeated");
        }

        ToggleView();
        if (BasketQuest != BasketQuestStage.Accepted)
            throw new System.Exception("Basket quest progress was lost on view change");
        ToggleView();
        WalkToSideTestPoint(new Vector3(0f, 0f, -9f));
    }

    void CheckSideQuestFinish()
    {
        Vector3 encounterPosition = Position;
        if (BasketQuest != BasketQuestStage.Accepted || DeliverBasketQuest())
            throw new System.Exception("Basket quest was delivered before recovery");
        WalkToSideTestPoint(BasketQuestPosition);
        if (!RecoverBasket() || RecoverBasket() || BasketQuest != BasketQuestStage.Recovered)
            throw new System.Exception("Basket recovery failed or repeated");
        ToggleView();
        if (BasketQuest != BasketQuestStage.Recovered)
            throw new System.Exception("Recovered basket was lost on view change");
        ToggleView();
        WalkToSideTestPoint(GetSideNpc(0).position);
        if (!TalkToSideNpc(0) || !DeliverBasketQuest() || DeliverBasketQuest() ||
            BasketQuest != BasketQuestStage.Completed || string.IsNullOrEmpty(SideQuestDialogue))
            throw new System.Exception("Basket delivery failed or repeated");
        WalkToSideTestPoint(encounterPosition);
    }

    void WalkToSideTestPoint(Vector3 target)
    {
        Navigate(target);
        int steps = 0;
        while (Vector3.Distance(Position, goal) > .001f && steps++ < 250)
            Advance(.1f);
        if (Vector3.Distance(Position, goal) > .01f || rules.Combat)
            throw new System.Exception("Side quest point was not reachable");
    }

    void CheckExpandedNavigationBounds()
    {
        if (WorldMinXZ.x != WorldMinX || WorldMinXZ.y != WorldMinZ ||
            WorldMaxXZ.x != WorldMaxX || WorldMaxXZ.y != WorldMaxZ)
            throw new System.Exception("Public world bounds do not match navigation limits");

        Vector3[] targets =
        {
            new Vector3(WorldMinX - 2f, 0f, WorldMinZ - 2f),
            new Vector3(WorldMaxX + 2f, 0f, WorldMinZ - 2f),
            new Vector3(WorldMaxX + 2f, 0f, WorldMaxZ + 2f),
            new Vector3(WorldMinX - 2f, 0f, WorldMaxZ + 2f)
        };
        Vector3[] corners =
        {
            new Vector3(WorldMinX, 0f, WorldMinZ),
            new Vector3(WorldMaxX, 0f, WorldMinZ),
            new Vector3(WorldMaxX, 0f, WorldMaxZ),
            new Vector3(WorldMinX, 0f, WorldMaxZ)
        };

        for (int i = 0; i < targets.Length; i++)
        {
            Navigate(targets[i]);
            if (Vector3.Distance(goal, corners[i]) > .001f)
                throw new System.Exception("Navigate did not clamp an expanded world corner");
            int steps = 0;
            while (Vector3.Distance(Position, goal) > .001f && steps++ < 100)
                Advance(.5f);
            if (Vector3.Distance(Position, corners[i]) > .01f)
                throw new System.Exception("Could not walk to expanded world corner " + i);
            if (rules.Combat)
                throw new System.Exception("Boundary traversal unexpectedly triggered combat");
        }

        Vector3 origin = new Vector3(0f, 0f, -9f);
        Vector3 westReturn = new Vector3(WorldMinX, 0f, origin.z);
        Navigate(westReturn);
        int returnSteps = 0;
        while (Vector3.Distance(Position, westReturn) > .001f && returnSteps++ < 100)
            Advance(.5f);
        if (Vector3.Distance(Position, westReturn) > .01f || rules.Combat)
            throw new System.Exception("Boundary traversal did not return along the safe west edge");

        Navigate(origin);
        returnSteps = 0;
        while (Vector3.Distance(Position, origin) > .001f && returnSteps++ < 100)
            Advance(.5f);
        if (Vector3.Distance(Position, origin) > .01f || rules.Combat)
            throw new System.Exception("Boundary traversal did not return to the original encounter approach");
        hero.position = origin;
        goal = origin;
    }
}
#endif
