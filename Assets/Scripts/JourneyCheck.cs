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
        Navigate(new Vector3(1,0,-1));
        for (int i=0; i<100 && !rules.Combat; i++) Advance(.02f);
        if (!rules.Combat || !Near(crystal)) throw new System.Exception("Gate encounter not reached");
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
        Navigate(altar.position);
        Advance(3);
        Activate();
        if (!complete) throw new System.Exception("Shrine not activated");
    }
}
#endif
