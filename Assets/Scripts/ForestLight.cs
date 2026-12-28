using UnityEngine;

[RequireComponent(typeof(Camera))]
public sealed class ForestLight : MonoBehaviour
{
    Material rays;
    Texture2D canopy;
    Camera view;

    public void Setup(Light sun)
    {
        view = GetComponent<Camera>();
        view.allowHDR = true;
        view.depthTextureMode |= DepthTextureMode.Depth;
        var shader = Resources.Load<Shader>("ForestLight");
        if (!shader || !shader.isSupported)
        {
            Debug.LogWarning("当前设备不支持林间光束，保留基础光照。");
            enabled = false;
            return;
        }
        rays = new Material(shader);
        const int size = 256;
        canopy = new Texture2D(size,size,TextureFormat.RGBA32,true,true);
        var pixels = new Color32[size*size];
        for (int i=0;i<pixels.Length;i++)
        {
            float x = (i%size)/(float)size, y = (i/size)/(float)size;
            float noise = .7f*Mathf.PerlinNoise(x*14,y*14)+.3f*Mathf.PerlinNoise(x*60,y*60);
            byte light = (byte)Mathf.Lerp(88,255,Mathf.SmoothStep(0,1,Mathf.InverseLerp(.34f,.59f,noise)));
            pixels[i] = new Color32(255,255,255,light);
        }
        canopy.SetPixels32(pixels);
        canopy.Apply(true,true);
        sun.cookie = canopy;
        sun.cookieSize2D = Vector2.one*32;
        rays.SetTexture("_Canopy",canopy);
        rays.SetMatrix("_Sun",sun.transform.worldToLocalMatrix);
    }

    void OnRenderImage(RenderTexture source, RenderTexture destination)
    {
        rays.SetMatrix("_ViewToWorld",view.cameraToWorldMatrix);
        rays.SetMatrix("_InvProjection",view.projectionMatrix.inverse);
        var bloom = RenderTexture.GetTemporary(Mathf.Max(1,source.width/4),Mathf.Max(1,source.height/4),0,source.format);
        try
        {
            bloom.filterMode = FilterMode.Bilinear;
            Graphics.Blit(source,bloom,rays,0);
            rays.SetTexture("_Bloom",bloom);
            Graphics.Blit(source,destination,rays,1);
        }
        finally { RenderTexture.ReleaseTemporary(bloom); }
    }

    void OnDestroy()
    {
        Destroy(rays);
        Destroy(canopy);
    }
}
