Shader "Custom/RecycleRevivalFactoryWall"
{
    Properties
    {
        [Header(Main Wall Colours)]
        _MetalColor ("Faded Teal Metal", Color) = (0.30, 0.48, 0.46, 1)
        _MetalLight ("Raised Metal Edge", Color) = (0.43, 0.59, 0.55, 1)
        _MetalDark ("Metal Groove", Color) = (0.19, 0.32, 0.32, 1)
        _BrickColor ("Old Brick", Color) = (0.55, 0.31, 0.22, 1)
        _MortarColor ("Mortar", Color) = (0.29, 0.27, 0.23, 1)
        _BeamColor ("Structural Beams", Color) = (0.19, 0.25, 0.24, 1)
        _RustColor ("Rust", Color) = (0.55, 0.27, 0.13, 1)

        [Header(Procedural Layout)]
        _BrickHeight ("Brick Section Height", Range(0.05, 0.8)) = 0.28
        _BrickRows ("Brick Rows", Range(2, 12)) = 6
        _BrickWidth ("Brick Width", Range(2, 12)) = 5
        _PanelCount ("Metal Panel Count", Range(2, 16)) = 8
        _RidgeStrength ("Corrugation Strength", Range(0, 1)) = 0.65
        _BeamFrequency ("Vertical Beam Frequency", Range(2, 12)) = 4

        [Header(Age and Wear)]
        _GrimeStrength ("Grime Strength", Range(0, 1)) = 0.28
        _WearStrength ("Paint Wear", Range(0, 1)) = 0.18
        _RustStrength ("Rust Strength", Range(0, 1)) = 0.18
        _NoiseScale ("Surface Variation", Range(2, 30)) = 12
        _WorldTiling ("World Tiling", Range(0.2, 8)) = 1

        [Header(Toon Lighting)]
        _Bands ("Light Bands", Range(2, 5)) = 3
        _ShadowAmount ("Shadow Darkness", Range(0, 1)) = 0.42
        _OutlineTint ("Dark Detail Tint", Color) = (0.12, 0.16, 0.15, 1)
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
            Name "UniversalForward"
            Tags { "LightMode" = "UniversalForward" }
            Cull Back
            ZWrite On

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS : TEXCOORD1;
                float2 uv : TEXCOORD2;
            };

            CBUFFER_START(UnityPerMaterial)
                half4 _MetalColor, _MetalLight, _MetalDark;
                half4 _BrickColor, _MortarColor, _BeamColor, _RustColor;
                half4 _OutlineTint;
                float _BrickHeight, _BrickRows, _BrickWidth, _PanelCount;
                float _RidgeStrength, _BeamFrequency;
                float _GrimeStrength, _WearStrength, _RustStrength;
                float _NoiseScale, _WorldTiling;
                float _Bands, _ShadowAmount;
            CBUFFER_END

            float Hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float Noise21(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float2 u = f * f * (3.0 - 2.0 * f);
                return lerp(lerp(Hash21(i), Hash21(i + float2(1,0)), u.x),
                            lerp(Hash21(i + float2(0,1)), Hash21(i + float2(1,1)), u.x), u.y);
            }

            Varyings vert(Attributes v)
            {
                Varyings o;
                VertexPositionInputs pos = GetVertexPositionInputs(v.positionOS.xyz);
                VertexNormalInputs n = GetVertexNormalInputs(v.normalOS);
                o.positionCS = pos.positionCS;
                o.positionWS = pos.positionWS;
                o.normalWS = n.normalWS;
                o.uv = v.uv;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 uv = i.uv;
                float2 worldUV = i.positionWS.xz * _WorldTiling;
                // Use UVs for the wall pattern; world-space noise keeps the wear from looking too repetitive.
                float noise = Noise21(i.positionWS.xz * _NoiseScale) * 0.65
                            + Noise21(i.positionWS.xy * (_NoiseScale * 0.47)) * 0.35;

                half3 col;
                float brickLimit = _BrickHeight;
                float isBrick = 1.0 - step(brickLimit, uv.y);

                // Bottom section: staggered, recessed mortar brickwork.
                float2 brickUV = uv * float2(_BrickWidth, _BrickRows);
                brickUV.x += fmod(floor(brickUV.y), 2.0) * 0.5;
                float2 brickCell = frac(brickUV);
                float brickEdge = min(min(brickCell.x, 1.0 - brickCell.x),
                                      min(brickCell.y, 1.0 - brickCell.y));
                float mortar = 1.0 - smoothstep(0.025, 0.065, brickEdge);
                float brickVariation = 0.86 + 0.22 * Hash21(floor(brickUV));
                half3 brick = lerp(_BrickColor.rgb * brickVariation, _MortarColor.rgb, mortar * 0.9);

                // Upper section: faded corrugated metal sheets.
                float2 metalUV = float2(uv.x * _PanelCount, (uv.y - brickLimit) / max(1.0 - brickLimit, 0.001));
                float ridge = 0.5 + 0.5 * cos(metalUV.x * 6.28318 * 2.0);
                half3 metal = lerp(_MetalDark.rgb, _MetalLight.rgb, smoothstep(0.28, 0.78, ridge) * _RidgeStrength + (1.0 - _RidgeStrength) * 0.5);
                float panelSeam = 1.0 - smoothstep(0.006, 0.018, abs(frac(metalUV.x) - 0.5));
                metal = lerp(metal, _OutlineTint.rgb, panelSeam * 0.55);

                // Dark structural uprights across the wall.
                float beamCell = abs(frac(uv.x * _BeamFrequency) - 0.5);
                float beamMask = 1.0 - smoothstep(0.025, 0.055, beamCell);
                half3 upper = lerp(metal, _BeamColor.rgb, beamMask * 0.88);

                col = lerp(upper, brick, isBrick);

                // A narrow horizontal steel strip where brick meets metal.
                float baseBand = 1.0 - smoothstep(0.006, 0.018, abs(uv.y - brickLimit));
                col = lerp(col, _BeamColor.rgb, baseBand * 0.95);

                // Small fastener dots on the metal sheets.
                float2 boltGrid = float2(uv.x * _PanelCount * 2.0, uv.y * 18.0);
                float2 boltLocal = frac(boltGrid) - 0.5;
                float bolt = 1.0 - smoothstep(0.035, 0.065, length(boltLocal));
                float upperOnly = step(brickLimit + 0.025, uv.y);
                col = lerp(col, _RustColor.rgb, bolt * upperOnly * 0.85);

                // Irregular aged paint, grime near the bottom, and light rust patches.
                float grimeGradient = 1.0 - smoothstep(0.0, 0.62, uv.y);
                float grime = smoothstep(0.42, 0.82, noise) * _GrimeStrength * grimeGradient;
                col = lerp(col, _OutlineTint.rgb, grime);

                float wear = smoothstep(0.72, 0.94, noise) * _WearStrength;
                col = lerp(col, _BrickColor.rgb * 1.18, wear * (1.0 - isBrick));
                float rust = smoothstep(0.76, 0.96, Noise21(i.positionWS.zy * (_NoiseScale * 0.7)));
                col = lerp(col, _RustColor.rgb, rust * _RustStrength * upperOnly);

                // Subtle toon lighting.
                half3 N = normalize(i.normalWS);
                float4 shadowCoord = TransformWorldToShadowCoord(i.positionWS);
                Light mainLight = GetMainLight(shadowCoord);
                half ndl = saturate(dot(N, normalize(mainLight.direction)) * 0.5 + 0.5);
                half band = floor(ndl * _Bands) / max(_Bands - 1.0, 1.0);
                half lighting = lerp(1.0 - _ShadowAmount, 1.0, saturate(band));
                col *= mainLight.color.rgb * lighting * mainLight.shadowAttenuation;

                return half4(col, 1.0);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ZWrite On
            ColorMask 0

            HLSLPROGRAM
            #pragma vertex ShadowVert
            #pragma fragment ShadowFrag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; };
            struct Varyings { float4 positionCS : SV_POSITION; };
            float3 _LightDirection;

            Varyings ShadowVert(Attributes v)
            {
                Varyings o;
                float3 posWS = TransformObjectToWorld(v.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(v.normalOS);
                o.positionCS = TransformWorldToHClip(ApplyShadowBias(posWS, normalWS, _LightDirection));
                return o;
            }

            half4 ShadowFrag(Varyings i) : SV_Target { return 0; }
            ENDHLSL
        }
    }
    FallBack Off
}
