Shader "Custom/SpellFx"
{
    Properties
    {
        _Color ("Color", Color) = (1, 1, 1, 1)
        _CoreColor ("Core Color", Color) = (1, 1, 1, 1)
        _Glow ("Glow", Float) = 1.5
        _Mode ("Mode", Float) = 0
        _SrcBlend ("Src Blend", Float) = 5
        _DstBlend ("Dst Blend", Float) = 10
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Lighting Off
        Blend [_SrcBlend] [_DstBlend]

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
                fixed4 color : COLOR;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                fixed4 color : COLOR;
                float3 worldNormal : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
            };

            fixed4 _Color;
            fixed4 _CoreColor;
            float _Glow;
            float _Mode;
            float _DstBlend;

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.uv;
                o.color = v.color;
                o.worldNormal = UnityObjectToWorldNormal(v.normal);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                fixed4 baseCol = _Color * i.color;
                float alpha = baseCol.a;
                float3 rgb = baseCol.rgb;

                if (_Mode > 1.5)
                {
                    // Mode 2: 3D luminous energy orb with hot core and soft silhouette
                    float3 n = normalize(i.worldNormal);
                    float3 v = normalize(UnityWorldSpaceViewDir(i.worldPos));
                    float ndotv = saturate(abs(dot(n, v)));
                    float core = pow(ndotv, 2.2);
                    float edge = pow(ndotv, 0.85);
                    rgb = lerp(baseCol.rgb, _CoreColor.rgb, core * 0.82);
                    alpha *= edge;
                }
                else if (_Mode > 0.5)
                {
                    // Mode 1: Feathered ribbon / aura / shockwave with luminous center
                    float across = saturate(sin(saturate(i.uv.y) * 3.14159265));
                    float along = sin(saturate(i.uv.x) * 3.14159265);
                    float core = pow(across, 2.0);
                    rgb = lerp(baseCol.rgb, _CoreColor.rgb, core * 0.65);
                    alpha *= pow(across, 0.75) * saturate(along * 2.4);
                }
                else
                {
                    // Mode 0: Crisp anime geometric sigil / rune / shard
                    float core = sin(saturate(i.uv.y) * 3.14159265);
                    rgb = lerp(baseCol.rgb, _CoreColor.rgb, core * 0.35);
                }

                rgb *= min(_Glow, 1.35);
                if (_DstBlend == 1) alpha *= .48;
                return fixed4(rgb, saturate(alpha));
            }
            ENDCG
        }
    }
}
