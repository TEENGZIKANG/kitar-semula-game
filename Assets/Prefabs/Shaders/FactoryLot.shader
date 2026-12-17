
Shader "RecycleRevival/FactoryBuildSlot"
{
    Properties
    {
        _GroundColor ("Ground Base Color", Color) = (0.48, 0.39, 0.26, 1)
        _GroundLight ("Ground Light Color", Color) = (0.62, 0.51, 0.35, 1)
        _GroundDark ("Ground Dark Color", Color) = (0.34, 0.29, 0.22, 1)

        _BorderColor ("Border Color", Color) = (0.95, 0.75, 0.22, 1)
        _BorderSecondary ("Border Highlight", Color) = (1.0, 0.91, 0.57, 1)

        _GridColor ("Grid Color", Color) = (0.75, 0.65, 0.47, 1)
        _ConcreteColor ("Concrete Edge", Color) = (0.40, 0.39, 0.34, 1)

        _BorderWidth ("Border Width", Range(0.005, 0.1)) = 0.025
        _DashScale ("Dash Frequency", Float) = 18
        _DashGap ("Dash Gap", Range(0.1, 0.9)) = 0.35

        _GridScale ("Grid Scale", Float) = 8
        _GridStrength ("Grid Strength", Range(0, 1)) = 0.12

        _NoiseScale ("Dirt Scale", Float) = 35
        _NoiseStrength ("Dirt Variation", Range(0, 1)) = 0.3

        _EdgeWidth ("Concrete Edge Width", Range(0.005, 0.1)) = 0.015
    }

    SubShader
    {
        Tags
        {
            "RenderPipeline" = "UniversalPipeline"
            "RenderType" = "Opaque"
            "Queue" = "Geometry"
        }

        Pass
        {
            Name "BuildSlot"
            Tags { "LightMode" = "UniversalForward" }

            Cull Off
            ZWrite On

            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)

                half4 _GroundColor;
                half4 _GroundLight;
                half4 _GroundDark;

                half4 _BorderColor;
                half4 _BorderSecondary;

                half4 _GridColor;
                half4 _ConcreteColor;

                float _BorderWidth;
                float _DashScale;
                float _DashGap;

                float _GridScale;
                float _GridStrength;

                float _NoiseScale;
                float _NoiseStrength;

                float _EdgeWidth;

            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv : TEXCOORD0;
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

                OUT.positionHCS =
                    TransformObjectToHClip(IN.positionOS.xyz);

                OUT.uv = IN.uv;

                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;

                // Dirt ground variation
                float noise = Hash21(
                    floor(uv * _NoiseScale)
                );

                float variation = lerp(
                    1.0,
                    noise,
                    _NoiseStrength
                );

                half3 ground = lerp(
                    _GroundDark.rgb,
                    _GroundLight.rgb,
                    variation
                );

                ground = lerp(
                    _GroundColor.rgb,
                    ground,
                    0.65
                );

                // Subtle construction grid
                float2 gridUV = uv * _GridScale;

                float2 grid = abs(
                    frac(gridUV) - 0.5
                );

                float gridLine = 1.0 - smoothstep(
                    0.47,
                    0.49,
                    max(grid.x, grid.y)
                );

                ground = lerp(
                    ground,
                    _GridColor.rgb,
                    gridLine * _GridStrength
                );

                // Distance to rectangular boundary
                float edgeDistance = min(
                    min(uv.x, 1.0 - uv.x),
                    min(uv.y, 1.0 - uv.y)
                );

                // Concrete outer edge
                float concrete = 1.0 - smoothstep(
                    _EdgeWidth,
                    _EdgeWidth + 0.003,
                    edgeDistance
                );

                half3 finalColor = lerp(
                    ground,
                    _ConcreteColor.rgb,
                    concrete
                );

                // Dashed construction boundary
                float border = 1.0 - smoothstep(
                    _BorderWidth,
                    _BorderWidth + 0.003,
                    edgeDistance
                );

                float2 borderUV = uv;

                // Use the longer edge direction for dash spacing
                float perimeterPosition =
                    (uv.x < 0.001 || uv.x > 0.999 ||
                     uv.x > uv.y && uv.x < 1.0 - uv.y)
                    ? uv.x
                    : uv.y;

                float dashPattern = frac(
                    perimeterPosition * _DashScale
                );

                float dash = step(
                    _DashGap,
                    dashPattern
                );

                float dashVisible = border * dash;

                half3 dashColor = lerp(
                    _BorderColor.rgb,
                    _BorderSecondary.rgb,
                    smoothstep(0.45, 0.55, dashPattern)
                );

                finalColor = lerp(
                    finalColor,
                    dashColor,
                    dashVisible
                );

                return half4(finalColor, 1);
            }

            ENDHLSL
        }
    }

    FallBack Off
}
