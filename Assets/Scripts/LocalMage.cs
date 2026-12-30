using System;
using System.IO;
using System.IO.Compression;
using System.Text;
using UnityEngine;

public partial class Frontier
{
    // The reference is for local use only. Do not copy it into Resources or the player.
    const string Archive = "9c548a0ff8c5db530cc3c5ef93508d84_8096360489177056452.zip";
    public bool LocalMagePackageLoaded { get; private set; }

    Transform LocalMage(Vector3 position)
    {
        LocalMagePackageLoaded = false;
        string path = FindLocalMageArchive();
        if (path == null) return Model("Mage",position,"7377cc",1.8f);

        using var file = File.OpenRead(path);
        using var zip = new ZipArchive(file,ZipArchiveMode.Read);
        if (zip.Entries.Count != 10 || !zip.Entries[9].Name.EndsWith(".pmx"))
            throw new InvalidDataException("本地角色包格式不匹配");
        using var reader = new BinaryReader(zip.Entries[9].Open());
        var header = reader.ReadBytes(17);
        if (Encoding.ASCII.GetString(header,0,4)!="PMX " || header[9]!=0 || header[10]!=0 ||
            header[11]!=2 || header[12]!=1 || header[14]!=2)
            throw new InvalidDataException("不支持的本地 PMX 编码");
        void SkipText() => reader.ReadBytes(reader.ReadInt32());
        for (int i=0;i<4;i++) SkipText();
        int count = reader.ReadInt32();
        if (count!=35853) throw new InvalidDataException("本地 PMX 顶点数不匹配");
        var vertices = new Vector3[count];
        var normals = new Vector3[count];
        var uv = new Vector2[count];
        Vector3 Vector() => new Vector3(reader.ReadSingle(), reader.ReadSingle(), -reader.ReadSingle());
        int[] skinBytes = {2,8,24,44};
        byte[] skin = new byte[48];
        var lowerLeft = Quaternion.AngleAxis(-34,Vector3.forward);
        var lowerRight = Quaternion.Inverse(lowerLeft);
        for (int i=0;i<count;i++)
        {
            vertices[i] = Vector() * .105f;
            normals[i] = Vector();
            uv[i] = new Vector2(reader.ReadSingle(),1-reader.ReadSingle());
            int mode=reader.ReadByte();
            int size=skinBytes[mode]+4;
            for (int cursor=0;cursor<size;)
            {
                int read=reader.Read(skin,cursor,size-cursor);
                if (read==0) throw new EndOfStreamException();
                cursor+=read;
            }
            // Lower the arms from the bind pose, blending at the shoulder via PMX weights.
            float arm=0;
            int influences=mode==0 ? 1 : mode==2 ? 4 : 2;
            for (int j=0;j<influences;j++)
            {
                int bone=BitConverter.ToInt16(skin,j*2);
                if (!(bone is >=19 and <=33 or >=37 and <=51 or >=91 and <=110 or >=122 and <=141)) continue;
                arm+=influences==1 ? 1 : influences==4 ? BitConverter.ToSingle(skin,8+j*4)
                    : j==0 ? BitConverter.ToSingle(skin,4) : 1-BitConverter.ToSingle(skin,4);
            }
            if (arm>0)
            {
                var pivot=new Vector3(Mathf.Sign(vertices[i].x)*1.1f,13.16f,-.05f)*.105f;
                var turn=Quaternion.Lerp(Quaternion.identity,pivot.x>0 ? lowerLeft : lowerRight,arm);
                vertices[i]=pivot+turn*(vertices[i]-pivot);
                normals[i]=turn*normals[i];
            }
        }
        int indexCount = reader.ReadInt32();
        if (indexCount<=0 || indexCount>1000000 || indexCount%3!=0)
            throw new InvalidDataException("本地 PMX 索引数量无效");
        var indices = new int[indexCount];
        for (int i=0;i<indices.Length;i++) indices[i]=reader.ReadUInt16();
        int textures = reader.ReadInt32();
        for (int i=0;i<textures;i++) SkipText();
        // The PMX references Chinese filenames, but the zip contains Japanese filenames.
        int[] slots = {8,7,5};
        var triangles = new System.Collections.Generic.List<int>[slots.Length];
        for (int i=0;i<slots.Length;i++) triangles[i]=new System.Collections.Generic.List<int>();
        int offset=0, groups=reader.ReadInt32();
        for (int i=0;i<groups;i++)
        {
            SkipText(); SkipText();
            reader.ReadBytes(65);
            int texture = reader.ReadSByte();
            reader.ReadBytes(4);
            SkipText();
            int length=reader.ReadInt32();
            // Expression overlays are morph targets, not part of the neutral face.
            if (texture!=4)
            {
                var group=triangles[texture==5 ? 2 : texture];
                for (int j=offset;j<offset+length;j++) group.Add(indices[j]);
            }
            offset+=length;
        }
        var model = new GameObject("Mage");
        var mesh = new Mesh { name="Local NPC", vertices=vertices, normals=normals, uv=uv, subMeshCount=3 };
        var mats = new Material[slots.Length];
        var shader = Resources.Load<Shader>("Traveler");
        for (int i=0;i<slots.Length;i++)
        {
            mesh.SetTriangles(triangles[i],i);
            using var png = zip.Entries[slots[i]].Open();
            using var bytes = new MemoryStream();
            png.CopyTo(bytes);
            var tex = new Texture2D(2,2,TextureFormat.RGBA32,true);
            if (!tex.LoadImage(bytes.ToArray(),true)) throw new InvalidDataException("角色贴图解码失败");
            mats[i] = new Material(shader) {mainTexture=tex};
        }
        model.AddComponent<MeshFilter>().sharedMesh=mesh;
        model.AddComponent<MeshRenderer>().sharedMaterials=mats;
        model.transform.position=position-Vector3.up*mesh.bounds.min.y;
        LocalMagePackageLoaded = true;
        return model.transform;
    }

    static string FindLocalMageArchive()
    {
        DirectoryInfo dataDirectory = new DirectoryInfo(Path.GetFullPath(Application.dataPath));
        DirectoryInfo projectDirectory = null;

        if (Application.isEditor)
        {
            if (!string.Equals(dataDirectory.Name, "Assets", StringComparison.OrdinalIgnoreCase))
                return null;
            projectDirectory = dataDirectory.Parent;
        }
        else
        {
            if (!dataDirectory.Name.EndsWith("_Data", StringComparison.OrdinalIgnoreCase))
                return null;

            DirectoryInfo buildDirectory = dataDirectory.Parent;
            if (buildDirectory == null) return null;

            if (string.Equals(buildDirectory.Name, "Builds", StringComparison.OrdinalIgnoreCase))
            {
                projectDirectory = buildDirectory.Parent;
            }
            else if (string.Equals(buildDirectory.Name, "ManaFrontierExpanded", StringComparison.OrdinalIgnoreCase) &&
                     buildDirectory.Parent != null &&
                     string.Equals(buildDirectory.Parent.Name, "Builds", StringComparison.OrdinalIgnoreCase))
            {
                projectDirectory = buildDirectory.Parent.Parent;
            }
        }

        if (projectDirectory == null) return null;
        string candidatePath = Path.Combine(projectDirectory.FullName, "Library", Archive);
        return File.Exists(candidatePath) ? candidatePath : null;
    }
}
