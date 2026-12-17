
Shader "RecycleRevival/Factory Concrete Floor"
{
    Properties
    {
        [Header(Concrete Appearance)]
        _BaseColor("Concrete Base", Color) = (0.49,0.48,0.43,1)
        _StainColor("Dirt Stains", Color) = (0.27,0.27,0.23,1)
        _GrainColor("Concrete Grain", Color) = (0.68,0.65,0.57,1)

        [Header(Tile Settings)]
        _TileSize("Tile Size (World Units)", Range(0.5,10)) = 2.0
        _TileRotation("Tile Rotation (Degrees)", Range(0,90)) = 0
        _JointWidth("Tile Joint Width", Range(0.005,0.08)) = 0.025
        _JointColor("Tile Joint Color", Color) = (0.25,0.25,0.22,1)

        [Header(Surface Details)]
        _StainScale("Stain Scale", Range(0.2,5)) = 1.2
        _StainStrength("Stain Strength", Range(0,1)) = 0.24
        _GrainScale("Grain Scale", Range(2,50)) = 20
        _GrainStrength("Grain Strength", Range(0,0.5)) = 0.10

        [Header(Cel Shading)]
        _ShadowAmount("Shadow Amount", Range(0,1)) = 0.35
    }

    SubShader
    {
        Tags
        {
            "RenderPipeline"="UniversalPipeline"
            "RenderType"="Opaque"
            "Queue"="Geometry"
        }

        Pass
        {
            Name "Forward"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile_fragment _ _SHADOWS_SOFT

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 normalWS : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
            };

            CBUFFER_START(UnityPerMaterial)

                half4 _BaseColor;
                half4 _StainColor;
                half4 _GrainColor;
                half4 _JointColor;

                float _TileSize;
                float _TileRotation;
                float _JointWidth;

                float _StainScale;
                float _StainStrength;
                float _GrainScale;
                float _GrainStrength;

                float _ShadowAmount;

            CBUFFER_END

            // Procedural random noise
            float Hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            // Smooth value noise
            float Noise21(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);

                float2 u = f * f * (3.0 - 2.0 * f);

                float a = Hash21(i);
                float b = Hash21(i + float2(1,0));
                float c = Hash21(i + float2(0,1));
                float d = Hash21(i + float2(1,1));

                return lerp(
                    lerp(a,b,u.x),
                    lerp(c,d,u.x),
                    u.y
                );
            }

            Varyings vert(Attributes input)
            {
                Varyings output;

                VertexPositionInputs pos =
                    GetVertexPositionInputs(input.positionOS.xyz);

                output.positionCS = pos.positionCS;
                output.positionWS = pos.positionWS;

                output.normalWS =
                    TransformObjectToWorldNormal(input.normalOS);

                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // World-space floor coordinates
                float2 worldPos = input.positionWS.xz;

                // Rotate tile layout around the world origin
                float angle = radians(_TileRotation);

                float s = sin(angle);
                float c = cos(angle);

                float2 rotatedPos = float2(
                    worldPos.x * c - worldPos.y * s,
                    worldPos.x * s + worldPos.y * c
                );

                // Prevent invalid tile sizes
                float tileSize = max(_TileSize, 0.01);

                // Tile coordinates
                float2 tileUV = rotatedPos / tileSize;

                // Distance to nearest tile edge
                float2 tileLocal = abs(frac(tileUV) - 0.5);

                float edgeDistance = min(
                    0.5 - tileLocal.x,
                    0.5 - tileLocal.y
                );

                // Visible concrete joints
                float joint = 1.0 - smoothstep(
                    _JointWidth / tileSize,
                    (_JointWidth + 0.012) / tileSize,
                    edgeDistance
                );

                // Base concrete colour
                half3 color = _BaseColor.rgb;

                // Large subtle dirt patches
                float stainNoise =
                    Noise21(worldPos * _StainScale * 0.35) * 0.65 +
                    Noise21(worldPos * _StainScale * 0.85) * 0.35;

                float stain = smoothstep(
                    0.40,
                    0.78,
                    stainNoise
                ) * _StainStrength;

                color = lerp(
                    color,
                    _StainColor.rgb,
                    stain
                );

                // Fine concrete grain
                float grainNoise = Noise21(
                    worldPos * _GrainScale
                );

                float grain = smoothstep(
                    0.72,
                    0.96,
                    grainNoise
                ) * _GrainStrength;

                color = lerp(
                    color,
                    _GrainColor.rgb,
                    grain
                );

                // Slightly darker tile joints
                color = lerp(
                    color,
                    _JointColor.rgb,
                    joint * 0.85
                );

                // Cel-shaded directional lighting
                half3 normal = normalize(input.normalWS);

                float4 shadowCoord =
                    TransformWorldToShadowCoord(input.positionWS);

                Light mainLight = GetMainLight(shadowCoord);

                half NdotL = saturate(
                    dot(normal, normalize(mainLight.direction))
                    * 0.5 + 0.5
                );

                half band = floor(NdotL * 3.0) / 2.0;

                half lighting = lerp(
                    1.0 - _ShadowAmount,
                    1.0,
                    saturate(band)
                );

                color *= lighting;
                color *= mainLight.color.rgb;
                color *= mainLight.shadowAttenuation;

                return half4(color, 1.0);
            }

            ENDHLSL
        }
    }

    FallBack Off
}
