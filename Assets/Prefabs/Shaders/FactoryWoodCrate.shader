Shader "RecycleRevival/Factory Wood Crate"
{
    Properties
    {
        _Wood("Wood Base", Color) = (0.48,0.29,0.15,1)
        _PlankLight("Plank Highlight", Color) = (0.68,0.46,0.26,1)
        _PlankDark("Plank Gap", Color) = (0.19,0.12,0.07,1)
        _Nail("Nail Colour", Color) = (0.19,0.21,0.20,1)
        _PlankCount("Planks Per Face", Range(2,10)) = 5
        _Wear("Wood Wear", Range(0,1)) = 0.22
    }
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry" }
        Pass
        {
            Name "Forward" Tags { "LightMode"="UniversalForward" }
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            struct A { float4 positionOS:POSITION; float3 normalOS:NORMAL; float2 uv:TEXCOORD0; };
            struct V { float4 positionCS:SV_POSITION; float3 normalWS:TEXCOORD0; float3 posWS:TEXCOORD1; float2 uv:TEXCOORD2; };
            V vert(A i) { V o; VertexPositionInputs p=GetVertexPositionInputs(i.positionOS.xyz); o.positionCS=p.positionCS; o.normalWS=TransformObjectToWorldNormal(i.normalOS); o.posWS=p.positionWS; o.uv=i.uv; return o; }
            float hash21(float2 p) { p=frac(p*float2(123.34,456.21)); p+=dot(p,p+45.32); return frac(p.x*p.y); }

            CBUFFER_START(UnityPerMaterial)
                half4 _Wood,_PlankLight,_PlankDark,_Nail;
                float _PlankCount,_Wear;
            CBUFFER_END
            half4 frag(V i):SV_Target
            {
                float2 p=i.uv*float2(_PlankCount,1);
                float grain=0.5+0.5*sin(p.y*55.0+p.x*2.0);
                half3 c=lerp(_Wood.rgb,_PlankLight.rgb,grain*0.28);
                float gap=1.0-smoothstep(0.012,0.035,abs(frac(p.x)-0.5));
                c=lerp(c,_PlankDark.rgb,gap*0.48);
                float2 ng=frac(i.uv*float2(_PlankCount,2));
                float nail=1.0-smoothstep(0.025,0.05,length(ng-float2(0.10,0.12)));
                c=lerp(c,_Nail.rgb,nail);
                float wear=hash21(floor(i.uv*float2(60,35)));
                c=lerp(c,_PlankLight.rgb*0.72,smoothstep(0.86,0.98,wear)*_Wear);
                Light l=GetMainLight();
                half ndl=saturate(dot(normalize(i.normalWS),normalize(l.direction))*0.5+0.5);
                c*=lerp(0.62,1.0,floor(ndl*3.0)/2.0)*l.color.rgb;
                return half4(c,1);
            }
            ENDHLSL
        }
    }
    FallBack Off
}