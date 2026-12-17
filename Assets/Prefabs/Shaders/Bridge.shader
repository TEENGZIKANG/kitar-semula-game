
Shader "RecycleRevival/StylizedStoneBridge"
{
    Properties
    {
        _StoneColor ("Main Stone Color", Color) = (0.48, 0.45, 0.39, 1)
        _LightStone ("Light Stone", Color) = (0.62, 0.58, 0.49, 1)
        _DarkStone ("Dark Stone", Color) = (0.32, 0.30, 0.26, 1)
        _MortarColor ("Mortar Color", Color) = (0.20, 0.19, 0.17, 1)

        _BlockScale ("Stone Block Size", Float) = 1.2
        _MortarWidth ("Mortar Width", Range(0.01, 0.2)) = 0.055
        _Variation ("Stone Variation", Range(0, 1)) = 0.35
        _CrackStrength ("Crack Strength", Range(0, 1)) = 0.25
        _Roughness ("Surface Roughness", Range(0, 1)) = 0.5
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
        }

        Pass
        {
            Name "StoneBridge"
            Tags { "LightMode" = "UniversalForward" }

            Cull Back
            ZWrite On

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _StoneColor;
                half4 _LightStone;
                half4 _DarkStone;
                half4 _MortarColor;

                float _BlockScale;
                float _MortarWidth;
                float _Variation;
                float _CrackStrength;
                float _Roughness;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS : TEXCOORD1;
            };

            float Hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                VertexPositionInputs posInputs =
                    GetVertexPositionInputs(IN.positionOS.xyz);

                OUT.positionHCS = posInputs.positionCS;
                OUT.positionWS = posInputs.positionWS;
                OUT.normalWS = TransformObjectToWorldNormal(IN.normalOS);

                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 normal = normalize(IN.normalWS);
                float3 worldPos = IN.positionWS;

                // Triplanar-style projection:
                // Top uses XZ, front uses XY, side uses ZY.
                float3 absNormal = abs(normal);

                float2 uv;

                if (absNormal.y > absNormal.x &&
                    absNormal.y > absNormal.z)
                {
                    uv = worldPos.xz;
                }
                else if (absNormal.x > absNormal.z)
                {
                    uv = worldPos.zy;
                }
                else
                {
                    uv = worldPos.xy;
                }

                // Stone block grid
                float2 gridUV = uv / max(_BlockScale, 0.01);

                float2 cell = floor(gridUV);
                float2 localUV = frac(gridUV);

                // Alternate rows for a brick-like pattern
                float rowOffset = fmod(abs(cell.y), 2.0) * 0.5;
                float2 adjustedCell = floor(
                    float2(gridUV.x + rowOffset, gridUV.y)
                );

                float2 adjustedUV = frac(
                    float2(gridUV.x + rowOffset, gridUV.y)
                );

                float randomValue = Hash21(adjustedCell);

                // Random stone colour
                half3 stoneColor = lerp(
                    _DarkStone.rgb,
                    _LightStone.rgb,
                    randomValue
                );

                stoneColor = lerp(
                    _StoneColor.rgb,
                    stoneColor,
                    _Variation
                );

                // Slightly rough surface variation
                float surfaceNoise = Hash21(floor(uv * 13.0));
                stoneColor *= lerp(
                    0.90,
                    1.08,
                    surfaceNoise * _Roughness
                );

                // Mortar lines
                float edgeDistance = min(
                    min(adjustedUV.x, 1.0 - adjustedUV.x),
                    min(adjustedUV.y, 1.0 - adjustedUV.y)
                );

                float mortar = 1.0 - smoothstep(
                    _MortarWidth,
                    _MortarWidth + 0.025,
                    edgeDistance
                );

                half3 finalColor = lerp(
                    stoneColor,
                    _MortarColor.rgb,
                    mortar
                );

                // Subtle irregular cracks inside selected blocks
                float crackNoise = Hash21(adjustedCell + 17.3);
                float crackLine = abs(
                    adjustedUV.x - (0.35 + 0.2 * sin(adjustedUV.y * 8.0))
                );

                float crack = smoothstep(
                    0.025,
                    0.0,
                    crackLine
                );

                crack *= step(0.82, crackNoise);
                crack *= (1.0 - mortar) * _CrackStrength;

                finalColor = lerp(
                    finalColor,
                    _MortarColor.rgb,
                    crack
                );

                // Simple stylized directional shading
                float3 lightDirection = normalize(
                    float3(-0.4, 0.8, -0.5)
                );

                float diffuse = saturate(
                    dot(normal, lightDirection)
                );

                float lighting = lerp(
                    0.65,
                    1.0,
                    diffuse
                );

                finalColor *= lighting;

                return half4(finalColor, 1);
            }

            ENDHLSL
        }
    }

    FallBack Off
}
