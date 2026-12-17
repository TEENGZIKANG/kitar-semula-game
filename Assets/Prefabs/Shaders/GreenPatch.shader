// Toon Grass Patch - flat ground shader for a Plane / Quad / any flat mesh (URP, unlit).
// Cheap: no raymarching, SRP Batcher friendly, so you can use it on hundreds of tiles.
// The pattern is based on WORLD position, so neighbouring planes with this material line up
// seamlessly (no visible tile borders unless you switch "Show tile edge" on).
// Contains: soft toon blotches (light / dark patches), small grass tufts, tiny flowers,
// optional wind shimmer and optional tile edge line.
Shader "Custom/ToonGrassPatch"
{
    Properties
    {
        [Header(Grass Colors)]
        _GrassColor ("Grass base",   Color) = (0.73, 0.87, 0.61, 1)
        _GrassLight ("Light patch",  Color) = (0.80, 0.92, 0.66, 1)
        _GrassDark  ("Dark patch",   Color) = (0.62, 0.80, 0.50, 1)
        _TuftColor  ("Grass tufts",  Color) = (0.50, 0.72, 0.40, 1)
        _Brightness ("Brightness",   Range(0.6, 1.4)) = 1.0

        [Header(Patches)]
        _PatchScale    ("Patch size (higher = smaller)", Range(0.3, 8)) = 2.0
        _PatchContrast ("Patch strength", Range(0, 1)) = 0.7

        [Header(Tufts)]
        _TuftDensity ("Tuft amount", Range(0, 1)) = 0.5
        _TuftScale   ("Tuft density (cells per unit)", Range(8, 60)) = 26

        [Header(Flowers)]
        _FlowerAmount ("Flower amount", Range(0, 0.5)) = 0.06
        _FlowerColorA ("Flower A", Color) = (1.00, 1.00, 0.95, 1)
        _FlowerColorB ("Flower B", Color) = (0.98, 0.84, 0.30, 1)
        _FlowerColorC ("Flower C", Color) = (0.95, 0.55, 0.70, 1)

        [Header(Extras)]
        [Toggle] _Shimmer ("Wind shimmer", Float) = 1
        _ShimmerStrength ("Shimmer strength", Range(0, 0.15)) = 0.05
        [Toggle] _ShowTileEdge ("Show tile edge (uses the mesh UV)", Float) = 0
        _EdgeColor ("Edge color", Color) = (0.55, 0.72, 0.42, 1)
        _EdgeWidth ("Edge width", Range(0.002, 0.08)) = 0.015

        [Header(Day Night)]
        _NightAmount ("Night Amount (local)", Range(0, 1)) = 0
        [Toggle] _UseGlobalNight ("Use Global _TownNightAmount", Float) = 1
        _NightTint ("Night Tint", Color) = (0.72, 0.78, 1.0, 1)
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry" }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        float _TownNightAmount;

        CBUFFER_START(UnityPerMaterial)
            half4 _GrassColor, _GrassLight, _GrassDark, _TuftColor;
            half4 _FlowerColorA, _FlowerColorB, _FlowerColorC, _EdgeColor;
            float _Brightness, _PatchScale, _PatchContrast;
            float _TuftDensity, _TuftScale, _FlowerAmount;
            float _Shimmer, _ShimmerStrength, _ShowTileEdge, _EdgeWidth;
            float _NightAmount, _UseGlobalNight;
            half4 _NightTint;
        CBUFFER_END

        struct Attributes
        {
            float4 positionOS : POSITION;
            float2 uv         : TEXCOORD0;
        };

        struct Varyings
        {
            float4 positionCS : SV_POSITION;
            float3 positionWS : TEXCOORD0;
            float2 uv         : TEXCOORD1;
        };

        Varyings vert(Attributes i)
        {
            Varyings o;
            o.positionWS = TransformObjectToWorld(i.positionOS.xyz);
            o.positionCS = TransformWorldToHClip(o.positionWS);
            o.uv = i.uv;
            return o;
        }
        ENDHLSL

        Pass
        {
            Name "ForwardUnlit"
            Tags { "LightMode"="UniversalForward" }
            Cull Back
            ZWrite On

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            float Hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float2 Hash22(float2 p)
            {
                return float2(Hash21(p), Hash21(p + 17.7));
            }

            float ValueNoise(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                f = f * f * (3.0 - 2.0 * f);
                float a = Hash21(i);
                float b = Hash21(i + float2(1, 0));
                float c = Hash21(i + float2(0, 1));
                float d = Hash21(i + float2(1, 1));
                return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
            }

            // one tuft of three blades, base at 'b' in cell space, height h
            float Tuft(float2 f, float2 b, float h)
            {
                float2 q = f - b;
                float m = 0.0;
                [unroll]
                for (int k = 0; k < 3; k++)
                {
                    float slope = (k - 1) * 0.45;
                    float x = q.x - slope * q.y;
                    float w = 0.055 * (1.0 - q.y / h);
                    float inside = step(0.0, q.y) * step(q.y, h) * step(abs(x), max(w, 0.0));
                    m = max(m, inside);
                }
                return m;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 wp = i.positionWS.xz;

                // ----- soft toon patches -----
                float n1 = ValueNoise(wp * _PatchScale * 0.5);
                float n2 = ValueNoise(wp * _PatchScale * 0.9 + 31.4);
                float lightMask = smoothstep(0.52, 0.58, n1) * _PatchContrast;
                float darkMask  = smoothstep(0.60, 0.66, n2) * _PatchContrast;

                half3 col = _GrassColor.rgb;
                col = lerp(col, _GrassLight.rgb, lightMask);
                col = lerp(col, _GrassDark.rgb, darkMask * (1.0 - lightMask));

                // ----- grass tufts -----
                float2 g = wp * _TuftScale;
                float2 id = floor(g);
                float2 f = frac(g);
                float2 r = Hash22(id);
                float present = step(r.x, _TuftDensity * 0.5);
                float2 b = float2(0.25 + 0.5 * r.y, 0.12 + 0.2 * Hash21(id + 5.3));
                float tuft = Tuft(f, b, 0.30) * present;
                col = lerp(col, _TuftColor.rgb, tuft);

                // ----- tiny flowers -----
                float2 gf = wp * 12.0;
                float2 idf = floor(gf);
                float2 ff = frac(gf);
                float2 rf = Hash22(idf + 91.7);
                float flower = step(rf.x, _FlowerAmount);
                float2 fp = float2(0.25 + 0.5 * rf.y, 0.25 + 0.5 * Hash21(idf + 3.1));
                float dF = length(ff - fp);
                half3 petal = _FlowerColorA.rgb;
                float pick = Hash21(idf + 12.3);
                if (pick > 0.66) petal = _FlowerColorC.rgb;
                else if (pick > 0.33) petal = _FlowerColorB.rgb;
                float petals = (1.0 - smoothstep(0.10, 0.13, dF)) * flower;
                float centre = (1.0 - smoothstep(0.03, 0.05, dF)) * flower;
                col = lerp(col, petal, petals);
                col = lerp(col, half3(0.95, 0.75, 0.2), centre);

                // ----- wind shimmer -----
                if (_Shimmer > 0.5)
                {
                    float w = sin(wp.x * 1.7 + wp.y * 1.1 - _Time.y * 1.2)
                            * sin(wp.x * 0.6 - wp.y * 0.9 + _Time.y * 0.7);
                    col += w * _ShimmerStrength * 0.5;
                }

                col *= _Brightness;

                // ----- optional tile edge -----
                if (_ShowTileEdge > 0.5)
                {
                    float e = min(min(i.uv.x, 1.0 - i.uv.x), min(i.uv.y, 1.0 - i.uv.y));
                    col = lerp(_EdgeColor.rgb, col, smoothstep(_EdgeWidth * 0.5, _EdgeWidth, e));
                }

                float night = lerp(_NightAmount, _TownNightAmount, _UseGlobalNight);
                col *= lerp(half3(1.0, 1.0, 1.0), _NightTint.rgb, night);
                return half4(col, 1.0);
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode"="DepthOnly" }
            ZWrite On
            ColorMask R
            Cull Back

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment fragDepth

            half4 fragDepth(Varyings i) : SV_Target
            {
                return 0;
            }
            ENDHLSL
        }
    }

    Fallback Off
}