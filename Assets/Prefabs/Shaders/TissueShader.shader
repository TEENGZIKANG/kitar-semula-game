Shader "RecycleRevival/Toon Tissue Paper"
{
    Properties
    {
        _TissueColor("Tissue Color", Color) = (0.92, 0.90, 0.85, 1)
        _CoreColor("Cardboard Core Color", Color) = (0.54, 0.36, 0.19, 1)
        _CoreInnerColor("Inner Tube Shadow Color", Color) = (0.24, 0.15, 0.08, 1)
        _CreaseColor("Sheet / Tear Seam", Color) = (0.72, 0.69, 0.63, 1)
        _ShadowTint("Shadow Tint", Color) = (0.42, 0.43, 0.52, 1)

        _CoreRadius("Cardboard Core Outer Radius", Range(0.05, 0.42)) = 0.18
        _CoreHoleRadius("Inner Hole Radius", Range(0.0, 0.35)) = 0.12
        _CoreRingSharpness("Core Edge Sharpness", Range(0.002, 0.08)) = 0.012
        _CapSpiralRings("Cap Roll Rings", Range(2, 24)) = 10

        _SheetWraps("Roll Wrap Rings", Range(2, 24)) = 10
        _PerforationLines("Tear / Sheet Lines", Range(1, 16)) = 6
        _WrinkleAmount("Soft Wrinkle / Crinkle", Range(0, 1)) = 0.25
        _Bands("Cel Shading Bands", Range(2, 4)) = 3
    }

    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry" }
        Pass
        {
            Name "Forward"
            Tags { "LightMode"="UniversalForward" }
            Cull Off

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct A
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                float2 uv         : TEXCOORD0;
            };

            struct V
            {
                float4 positionCS : SV_POSITION;
                float3 normalWS   : TEXCOORD0;
                float3 posWS      : TEXCOORD1;
                float3 posOS      : TEXCOORD2;
                float3 normalOS   : TEXCOORD3;
                float2 uv         : TEXCOORD4;
            };

            CBUFFER_START(UnityPerMaterial)
                half4 _TissueColor;
                half4 _CoreColor;
                half4 _CoreInnerColor;
                half4 _CreaseColor;
                half4 _ShadowTint;

                float _CoreRadius;
                float _CoreHoleRadius;
                float _CoreRingSharpness;
                float _CapSpiralRings;

                float _SheetWraps;
                float _PerforationLines;
                float _WrinkleAmount;
                float _Bands;
            CBUFFER_END

            float hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float noise2D(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float2 u = f * f * (3.0 - 2.0 * f);
                return lerp(
                    lerp(hash21(i), hash21(i + float2(1.0, 0.0)), u.x),
                    lerp(hash21(i + float2(0.0, 1.0)), hash21(i + float2(1.0, 1.0)), u.x),
                    u.y
                );
            }

            V vert(A i)
            {
                V o;
                VertexPositionInputs p = GetVertexPositionInputs(i.positionOS.xyz);
                o.positionCS = p.positionCS;
                o.normalWS = TransformObjectToWorldNormal(i.normalOS);
                o.posWS = p.positionWS;
                o.posOS = i.positionOS.xyz;
                o.normalOS = i.normalOS;
                o.uv = i.uv;
                return o;
            }

            half4 frag(V i, bool isFront : SV_IsFrontFace) : SV_Target
            {
                half3 N = normalize(i.normalWS);
                if (!isFront) N = -N;

                float3 nOS = normalize(i.normalOS);
                float isCapMask = smoothstep(0.65, 0.85, abs(nOS.y));
                float radialDist = length(i.posOS.xz);
                float angle = atan2(i.posOS.z, i.posOS.x);

                // Soft paper crinkle
                float crinkle = noise2D(i.uv * float2(12.0, 12.0) + i.posWS.xy * 4.0);
                float wrinkleShade = (crinkle - 0.5) * 0.16 * _WrinkleAmount;

                // Side roll wrap & perforation lines
                float wrapWave = sin(i.uv.x * 6.283185 * _SheetWraps);
                float wrapLine = smoothstep(0.92, 0.99, abs(wrapWave)) * 0.25;
                float perfCoord = abs(frac(i.uv.x * _PerforationLines) - 0.5) * 2.0;
                float perfLine = step(0.92, perfCoord) * 0.30;

                half3 sideCol = lerp(_TissueColor.rgb, _CreaseColor.rgb, saturate(wrapLine + perfLine));

                // Top & bottom cap: concentric tissue rings + cardboard core ring
                float capRings = sin((radialDist * 35.0 + angle * 0.5) * (_CapSpiralRings / 10.0));
                float capRingLine = smoothstep(0.85, 0.99, abs(capRings)) * 0.16;
                half3 capCol = lerp(_TissueColor.rgb, _CreaseColor.rgb, capRingLine);

                // Cardboard core band between _CoreHoleRadius and _CoreRadius
                float outerEdge = 1.0 - smoothstep(_CoreRadius - _CoreRingSharpness, _CoreRadius + _CoreRingSharpness, radialDist);
                float innerHole = 1.0 - smoothstep(max(_CoreHoleRadius - _CoreRingSharpness, 0.0), _CoreHoleRadius + _CoreRingSharpness, radialDist);
                float coreBand = saturate(outerEdge - innerHole);

                // Subtle cardboard edge highlight & inner tube recess
                float coreRim = smoothstep(_CoreRadius - _CoreRingSharpness * 1.5, _CoreRadius, radialDist) * outerEdge;
                half3 cardboardCol = lerp(_CoreColor.rgb, _CoreColor.rgb * 1.25, coreRim * 0.6);
                capCol = lerp(capCol, cardboardCol, coreBand);
                capCol = lerp(capCol, _CoreInnerColor.rgb, innerHole);

                half3 baseCol = lerp(sideCol, capCol, isCapMask) + wrinkleShade;

                // Stepped cel lighting with shadow tint
                float4 shadowCoord = TransformWorldToShadowCoord(i.posWS);
                Light l = GetMainLight(shadowCoord);
                half ndl = saturate(dot(N, normalize(l.direction)) * 0.5 + 0.5);
                float bands = max(_Bands, 2.0);
                float cel = (floor(ndl * bands) / (bands - 1.0)) * l.shadowAttenuation;

                // Soft matte tissue rim highlight
                half3 V = normalize(GetWorldSpaceViewDir(i.posWS));
                float rim = step(0.76, 1.0 - saturate(dot(N, V))) * 0.14;

                half3 lit = lerp(_ShadowTint.rgb * baseCol, baseCol * l.color.rgb, cel) + _TissueColor.rgb * rim;
                return half4(lit, 1.0);
            }
            ENDHLSL
        }
    }
    FallBack Off
}