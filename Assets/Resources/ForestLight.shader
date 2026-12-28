Shader "Hidden/ForestLight"
{
    Properties
    {
        _MainTex ("Scene", 2D) = "white" {}
        _Bloom ("Highlights", 2D) = "black" {}
        _Canopy ("Leaves", 2D) = "white" {}
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        CGINCLUDE
        #include "UnityCG.cginc"
        sampler2D _MainTex, _Bloom, _Canopy;
        UNITY_DECLARE_DEPTH_TEXTURE(_CameraDepthTexture);
        float4 _MainTex_TexelSize, _Bloom_TexelSize;
        float4x4 _InvProjection, _ViewToWorld, _Sun;

        half4 glow(v2f_img i) : SV_Target
        {
            float2 d = _MainTex_TexelSize.xy;
            half3 c = (tex2D(_MainTex,i.uv+d).rgb + tex2D(_MainTex,i.uv-d).rgb
                     + tex2D(_MainTex,i.uv+d*float2(1,-1)).rgb
                     + tex2D(_MainTex,i.uv-d*float2(1,-1)).rgb)*.25;
            return half4(min(1.5,max(0,c-.78)),1);
        }

        half4 compose(v2f_img i) : SV_Target
        {
            float2 uv = i.uv;
            #if UNITY_UV_STARTS_AT_TOP
            if (_MainTex_TexelSize.y < 0) uv.y = 1-uv.y;
            #endif
            float depth = SAMPLE_DEPTH_TEXTURE(_CameraDepthTexture,uv);
            #if defined(UNITY_REVERSED_Z)
            depth = 1-depth;
            #endif
            float4 p = mul(_InvProjection,float4(uv*2-1,depth*2-1,1));
            float3 end = p.xyz/p.w;
            float3 start = float3(end.xy*unity_OrthoParams.w,0);
            float3 ray = end-start;
            float dist = min(length(ray),27);
            float3 step = normalize(ray)*dist/12;
            float shafts = 0;
            // Integrate the same canopy mask that filters the directional light.
            [unroll] for (int j=0;j<12;j++)
            {
                float4 world = mul(_ViewToWorld,float4(start+step*(j+.5),1));
                float2 sunUV = mul(_Sun,world).xy/32+.5;
                shafts += saturate((tex2Dlod(_Canopy,float4(sunUV,0,1)).a-.72)*3.6)
                    * saturate((8-world.y)*.3);
            }
            float2 d = _Bloom_TexelSize.xy*1.65;
            half3 halo = (tex2D(_Bloom,i.uv+d).rgb + tex2D(_Bloom,i.uv-d).rgb
                        + tex2D(_Bloom,i.uv+d*float2(1,-1)).rgb
                        + tex2D(_Bloom,i.uv-d*float2(1,-1)).rgb)*.25;
            half3 c = tex2D(_MainTex,i.uv).rgb;
            c += halo*.34 + half3(1,.80,.49)*shafts*dist*.0011;
            c *= 1-.23*dot(i.uv-.5,i.uv-.5);
            return half4(c,1);
        }
        ENDCG
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment glow
            ENDCG
        }
        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert_img
            #pragma fragment compose
            ENDCG
        }
    }
}
