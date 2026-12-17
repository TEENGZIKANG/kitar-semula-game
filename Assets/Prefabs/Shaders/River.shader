// Recycle Revival / Stylized River Stream - flat river shader for a Plane or Quad (URP, unlit).
// Based on your StylizedRiver (same colours, ripples, foam), extended with:
//   * a meandering river channel that flows along the plane's local Z axis
//   * sand banks on the left and/or right side (switchable), wet sand next to the water
//   * stones scattered on the banks
//   * stones and/or a sand bar (island) in the middle of the stream, with foam around them
//   * grass-coloured ground outside the banks so the plane blends into your map
// Everything is measured in WORLD units (the plane's scale is taken into account), so the same
// settings look the same on any plane size. For a plane built from several pieces, make each
// piece's length a multiple of "Bend length" so the river lines up at the joins.
Shader "RecycleRevival/StylizedRiverStream"
{
    Properties
    {
        [Header(Water Colors)]
        _DeepColor ("Deep Water", Color) = (0.025, 0.28, 0.48, 1)
        _ShallowColor ("Shallow Water", Color) = (0.12, 0.65, 0.75, 1)
        _WaveColor ("Wave Highlight", Color) = (0.48, 0.88, 0.88, 1)
        _FoamColor ("Foam Color", Color) = (0.75, 0.95, 0.91, 1)

        [Header(Water Motion)]
        _WaveScale ("Wave Scale", Float) = 2.5
        _WaveSpeed ("Wave Speed", Float) = 0.65
        _FlowSpeed ("Flow speed (downstream)", Range(0, 3)) = 0.8
        _RippleStrength ("Ripple Strength", Range(0, 1)) = 0.35
        _FoamStrength ("Foam Strength", Range(0, 1)) = 0.4
        _FoamWidth ("Shore foam width", Range(0.02, 0.5)) = 0.18
        _ColorVariation ("Color Variation", Range(0, 1)) = 0.5
        _ShallowWidth ("Shallow zone width", Range(0.1, 3)) = 0.9

        [Header(River Shape)]
        _MeshSize ("Mesh size in units (Plane = 10, Quad = 1)", Float) = 10
        _RiverWidth ("River width", Range(0.5, 8)) = 3
        _BendAmplitude ("Bend amount", Range(0, 3)) = 0.9
        _BendLength ("Bend length", Range(4, 30)) = 12
        _ShoreWobble ("Shore wobble", Range(0, 0.8)) = 0.25
        _Seed ("Shape seed", Range(0, 10)) = 1

        [Header(Banks)]
        _SandColor ("Dry sand", Color) = (0.93, 0.85, 0.62, 1)
        _WetSandColor ("Wet sand", Color) = (0.78, 0.68, 0.46, 1)
        _BankWidth ("Bank width", Range(0, 3)) = 0.8
        [Toggle] _LeftBank ("Bank on the left", Float) = 1
        [Toggle] _RightBank ("Bank on the right", Float) = 1

        [Header(Stones)]
        _StoneColor ("Stone light", Color) = (0.66, 0.68, 0.72, 1)
        _StoneDark ("Stone dark", Color) = (0.42, 0.44, 0.50, 1)
        _StoneSize ("Stone size", Range(0.5, 2)) = 1
        _Stones ("Stones on banks", Range(0, 1)) = 0.35
        _StoneScale ("Bank stone spacing", Range(0.4, 2)) = 0.9
        _CenterStones ("Stones in the stream", Range(0, 1)) = 0.35

        [Header(Center Sand Bar)]
        _CenterBar ("Sand bar width (0 = off)", Range(0, 4)) = 0
        _BarLength ("Sand bar length", Range(1, 10)) = 3.5

        [Header(Ground)]
        _GroundColor ("Ground (grass)", Color) = (0.73, 0.87, 0.61, 1)
        _GroundDark ("Ground dark patch", Color) = (0.62, 0.80, 0.50, 1)
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
        }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        CBUFFER_START(UnityPerMaterial)
            half4 _DeepColor, _ShallowColor, _WaveColor, _FoamColor;
            half4 _SandColor, _WetSandColor, _StoneColor, _StoneDark, _GroundColor, _GroundDark;
            float _WaveScale, _WaveSpeed, _FlowSpeed, _RippleStrength, _FoamStrength, _FoamWidth;
            float _ColorVariation, _ShallowWidth;
            float _MeshSize, _RiverWidth, _BendAmplitude, _BendLength, _ShoreWobble, _Seed;
            float _BankWidth, _LeftBank, _RightBank;
            float _StoneSize, _Stones, _StoneScale, _CenterStones;
            float _CenterBar, _BarLength;
        CBUFFER_END

        struct Attributes
        {
            float4 positionOS : POSITION;
            float2 uv         : TEXCOORD0;
        };

        struct Varyings
        {
            float4 positionHCS : SV_POSITION;
            float2 ab          : TEXCOORD0;   // A = across (world units), B = along the river
        };

        Varyings vert(Attributes IN)
        {
            Varyings OUT;
            float3 posWS = TransformObjectToWorld(IN.positionOS.xyz);
            OUT.positionHCS = TransformWorldToHClip(posWS);

            float3 axisX = float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20);
            float3 axisZ = float3(unity_ObjectToWorld._m02, unity_ObjectToWorld._m12, unity_ObjectToWorld._m22);
            float planeW = _MeshSize * length(axisX);
            float planeL = _MeshSize * length(axisZ);

            OUT.ab = float2((IN.uv.x - 0.5) * planeW, IN.uv.y * planeL);
            return OUT;
        }
        ENDHLSL

        Pass
        {
            Name "River"
            Tags { "LightMode" = "UniversalForward" }

            Cull Off
            ZWrite On

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            static const float TAU = 6.2831853;

            float Hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float VNoise(float2 p)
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

            // ---------------- river centre line and width ----------------
            float Center(float B)
            {
                float k = TAU / _BendLength;
                return _BendAmplitude * (sin(B * k + _Seed) + 0.35 * sin(B * k * 2.0 + _Seed * 2.3));
            }

            float HalfW(float B)
            {
                float k = TAU / _BendLength;
                return _RiverWidth * 0.5 * (1.0 + 0.12 * sin(B * k * 3.0 + _Seed * 1.7));
            }

            // signed distance to the shore: < 0 in the water, > 0 on land
            void RiverSD(float A, float B, out float sd, out float side)
            {
                float d = A - Center(B);
                side = (d < 0.0) ? -1.0 : 1.0;
                float k = TAU / _BendLength;
                float wob = (sin(B * k * 5.0 + side * 2.1 + _Seed) * 0.5 + sin(B * k * 11.0 + side * 4.3 + _Seed * 3.0) * 0.5)
                          * _ShoreWobble * 0.5;
                sd = abs(d) - (HalfW(B) + wob);
            }

            float BankW(float side)
            {
                return ((side < 0.0) ? _LeftBank : _RightBank) * _BankWidth;
            }

            // ---------------- sand bar in the middle (signed distance, < 0 inside) ----------------
            float BarSD(float A, float B)
            {
                if (_CenterBar < 0.01) return 100.0;
                float P = _BarLength * 2.4;
                float idx = floor(B / P);
                float h1 = Hash21(float2(idx, 3.7 + _Seed));
                float h2 = Hash21(float2(idx, 9.1 + _Seed));
                float h3 = Hash21(float2(idx, 21.3 + _Seed));
                if (h1 > 0.75) return 100.0;

                float Bc = (idx + 0.5) * P;
                float Ac = Center(Bc) + (h2 - 0.5) * HalfW(Bc) * 0.6;
                float axw = _CenterBar * 0.5 * (0.7 + 0.6 * h3);
                float ayl = _BarLength * 0.5 * (0.8 + 0.4 * h2);
                float2 d = float2((A - Ac) / axw, (B - Bc) / ayl);
                float ang = atan2(d.y, d.x);
                float m = length(d) / (1.0 + 0.12 * sin(ang * 3.0 + h3 * 6.0) + 0.06 * sin(ang * 5.0 + h2 * 5.0));
                return (m - 1.0) * min(axw, ayl);
            }

            // ---------------- stones in the stream ----------------
            float CenterStoneSD(float A, float B, out float2 q, out float rad, out float seed)
            {
                q = float2(0, 0);
                rad = 1.0;
                seed = 0.0;
                if (_CenterStones < 0.01) return 100.0;

                float sp = 2.0;
                float idx = floor(B / sp);
                float h1 = Hash21(float2(idx, 1.3 + _Seed));
                float h2 = Hash21(float2(idx, 5.9 + _Seed));
                float h3 = Hash21(float2(idx, 12.7 + _Seed));
                if (h1 > _CenterStones) return 100.0;

                float Bc = (idx + 0.3 + 0.4 * h3) * sp;
                float Ac = Center(Bc) + (h2 - 0.5) * 2.0 * HalfW(Bc) * 0.6;
                rad = min((0.16 + 0.16 * h3) * _StoneSize, 0.55);
                seed = h2 * 10.0 + idx;
                q = float2(A - Ac, B - Bc);
                float ang = atan2(q.y, q.x);
                float edge = 1.0 + 0.14 * sin(ang * 4.0 + seed * 6.0) + 0.07 * sin(ang * 7.0 + seed * 2.0);
                return length(q) - rad * edge;
            }

            // ---------------- stones on the banks ----------------
            float BankStoneSD(float A, float B, out float2 q, out float rad, out float seed)
            {
                q = float2(0, 0);
                rad = 1.0;
                seed = 0.0;
                if (_Stones < 0.01) return 100.0;

                float cs = _StoneScale;
                float2 id = floor(float2(A, B) / cs);
                float h1 = Hash21(id + _Seed * 3.1);
                float h2 = Hash21(id + 17.3 + _Seed);
                float h3 = Hash21(id + 41.9);
                if (h1 > _Stones) return 100.0;

                float2 c = (id + float2(0.3 + 0.4 * h2, 0.3 + 0.4 * h3)) * cs;
                rad = min(cs * (0.10 + 0.14 * h2) * _StoneSize, cs * 0.3);

                float sdc, side;
                RiverSD(c.x, c.y, sdc, side);
                float bw = BankW(side);
                if (sdc < rad + 0.06 || sdc > bw + 0.15) return 100.0;

                seed = h3 * 10.0 + id.x * 1.7 + id.y * 3.1;
                q = float2(A, B) - c;
                float ang = atan2(q.y, q.x);
                float edge = 1.0 + 0.14 * sin(ang * 4.0 + seed * 6.0) + 0.07 * sin(ang * 7.0 + seed * 2.0);
                return length(q) - rad * edge;
            }

            half3 StoneShade(float2 q, float rad)
            {
                float2 n2 = q / max(rad, 0.001);
                float r = length(n2);
                float lightF = dot(n2, normalize(float2(-0.5, 0.7)));
                float face = saturate(0.55 + 0.45 * lightF);
                half3 c = lerp(_StoneDark.rgb, _StoneColor.rgb, face);
                c += 0.08 * smoothstep(0.5, 0.0, length(n2 - float2(-0.25, 0.3)));
                c *= 1.0 - 0.25 * smoothstep(0.78, 1.0, r);
                return c;
            }

            half3 GroundColor(float A, float B)
            {
                float n = VNoise(float2(A, B) * 0.6);
                half3 c = lerp(_GroundColor.rgb, _GroundDark.rgb, smoothstep(0.55, 0.62, n));
                return c;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float A = IN.ab.x;
                float B = IN.ab.y;
                float t = _Time.y * _WaveSpeed;
                float flow = _Time.y * _FlowSpeed;

                float sd, side;
                RiverSD(A, B, sd, side);
                float bw = BankW(side);

                // ----- ground -----
                half3 col = GroundColor(A, B);

                // ----- sand bank -----
                if (sd > 0.0 && bw > 0.001)
                {
                    float edgeNoise = (VNoise(float2(A, B) * 1.7) - 0.5) * 0.3;
                    float sandMask = 1.0 - smoothstep(bw * 0.85, bw, sd + edgeNoise);
                    half3 sand = lerp(_WetSandColor.rgb, _SandColor.rgb, smoothstep(0.0, bw * 0.4, sd));
                    if (Hash21(floor(float2(A, B) * 22.0)) > 0.94) sand *= 0.93;
                    col = lerp(col, sand, sandMask);
                }

                // ----- distances to anything that is not water -----
                float2 qc; float rc; float sc;
                float sdCenterStone = CenterStoneSD(A, B, qc, rc, sc);
                float sdBar = BarSD(A, B);
                float dW = min(-sd, min(sdBar, sdCenterStone));      // > 0 inside the water

                // ----- water -----
                if (dW > -0.05)
                {
                    float2 uv = float2(A, B - flow);

                    float variation = sin(uv.x * 0.7 + uv.y * 0.45 + t * 0.25) * 0.5 + 0.5;
                    half3 body = lerp(_DeepColor.rgb, _ShallowColor.rgb, saturate(variation * _ColorVariation + 0.25));
                    float depthT = smoothstep(0.0, _ShallowWidth, dW);
                    half3 water = lerp(_ShallowColor.rgb, body, depthT);

                    float ripple1 = sin((uv.x + uv.y * 0.5) * _WaveScale * 2.0 + t * 2.0);
                    float ripple2 = sin((uv.y - uv.x * 0.35) * _WaveScale * 1.5 - t * 1.4);
                    float ripples = (ripple1 + ripple2) * 0.25 + 0.5;
                    float highlight = smoothstep(0.72, 0.96, ripples);
                    water = lerp(water, _WaveColor.rgb, highlight * _RippleStrength);

                    float foamPattern = sin(uv.x * 3.0 + uv.y * 1.7 + t * 1.8) * cos(uv.y * 2.5 - t);
                    float foam = smoothstep(0.78, 0.96, foamPattern);
                    water = lerp(water, _FoamColor.rgb, foam * _FoamStrength);

                    // foam along the shore, the sand bar and around the stones
                    float edgeFoam = 1.0 - smoothstep(0.0, _FoamWidth, dW);
                    float fn = VNoise(float2(A * 2.5, (B - flow * 0.8) * 2.5));
                    float shoreFoam = edgeFoam * smoothstep(0.25, 0.6, fn + edgeFoam * 0.6);
                    water = lerp(water, _FoamColor.rgb, saturate(shoreFoam * (0.3 + _FoamStrength * 1.4)));

                    col = lerp(col, water, smoothstep(0.0, 0.03, dW));
                }

                // ----- sand bar in the middle -----
                if (sdBar < 0.03)
                {
                    float wetBar = 1.0 - smoothstep(0.0, 0.3, -sdBar);
                    half3 barSand = lerp(_SandColor.rgb, _WetSandColor.rgb, wetBar);
                    if (Hash21(floor(float2(A, B) * 22.0)) > 0.94) barSand *= 0.93;
                    col = lerp(col, barSand, 1.0 - smoothstep(-0.03, 0.0, sdBar));
                }

                // ----- stones on the banks -----
                float2 qb; float rb; float sb;
                float sdBank = BankStoneSD(A, B, qb, rb, sb);
                if (sdBank < 0.4 * rb + 0.05)
                {
                    float shadow = 1.0 - smoothstep(0.9, 1.15, length(qb - float2(0.22, -0.28) * rb) / max(rb, 0.001));
                    float inside = 1.0 - smoothstep(-0.02, 0.02, sdBank);
                    col *= 1.0 - 0.22 * shadow * (1.0 - inside);
                    col = lerp(col, StoneShade(qb, rb), inside);
                }

                // ----- stones in the stream -----
                if (sdCenterStone < 0.4 * rc + 0.05)
                {
                    float inside = 1.0 - smoothstep(-0.02, 0.02, sdCenterStone);
                    col = lerp(col, StoneShade(qc, rc), inside);
                }

                return half4(col, 1.0);
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }
            ZWrite On
            ColorMask R
            Cull Off

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment fragDepth

            half4 fragDepth(Varyings IN) : SV_Target
            {
                return 0;
            }
            ENDHLSL
        }
    }

    FallBack Off
}