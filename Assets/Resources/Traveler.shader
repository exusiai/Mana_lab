Shader "Hidden/Traveler"
{
    Properties { _MainTex ("Albedo", 2D) = "white" {} }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        Cull Off
        CGPROGRAM
        #pragma surface surf Toon fullforwardshadows addshadow
        sampler2D _MainTex;
        struct Input { float2 uv_MainTex; };
        half4 LightingToon(SurfaceOutput s, half3 lightDir, half atten)
        {
            half ramp = smoothstep(-.1,.15,dot(s.Normal,lightDir));
            return half4(s.Albedo * _LightColor0.rgb * atten * (.12+.53*ramp),1);
        }
        void surf(Input i, inout SurfaceOutput o)
        {
            half3 color = tex2D(_MainTex,i.uv_MainTex).rgb;
            o.Albedo = color*.72;
            o.Emission = color*half3(.36,.34,.37);
        }
        ENDCG
    }
}
