// Cartoon Road Tile  -  Unity 6 (6000.x) / URP 17.x
// Put this material on a Unity Plane (or the top of a flat Cube) and tick which sides the road leaves through:
//   N + S            = straight road        N + E (etc.) = corner
//   N + E + S        = T-junction           N + E + S + W = 4-way crossroad
//   only one arm     = dead end
// Rotate the plane in 90 degree steps to change direction. Tiles that touch must use the same Road Width,
// Curb Width, Sidewalk Width and have arms on the sides that meet, then the road continues seamlessly.
// No textures, no loops, SRP Batcher + GPU instancing compatible. Receives shadows from your buildings.

Shader "Stylized/Cartoon Road"
{
    Properties
    {
        [Header(Tile)]
        _MeshSize ("Mesh Size XZ (Unity Plane = 10, Cube = 1)", Vector) = (10, 1, 10, 0)
        [Enum(UnityEngine.Rendering.CullMode)] _Cull ("Cull", Float) = 2

        [Header(Road Arms Which Sides The Road Leaves Through)]
        [Toggle] _ArmN ("North (+Z)", Float) = 1
        [Toggle] _ArmE ("East (+X)", Float) = 0
        [Toggle] _ArmS ("South (-Z)", Float) = 1
        [Toggle] _ArmW ("West (-X)", Float) = 0

        [Header(Layout in meters)]
        _RoadWidth ("Road Width", Range(2, 12)) = 5
        _CurbWidth ("Curb Width", Range(0.05, 1)) = 0.25
        _SidewalkWidth ("Sidewalk Width", Range(0.5, 6)) = 2
        _CornerRadius ("Turn Outer Corner Radius", Range(0, 6)) = 3
        _Fillet ("Junction Inner Corner Roundness", Range(0.05, 4)) = 1.8

        [Header(Colors)]
        _AsphaltColor ("Asphalt", Color) = (0.40, 0.42, 0.55, 1)
        _AsphaltAlt ("Asphalt Patches", Color) = (0.45, 0.47, 0.60, 1)
        _CurbColor ("Curb", Color) = (0.95, 0.92, 0.84, 1)
        _SidewalkColor ("Sidewalk", Color) = (0.86, 0.80, 0.70, 1)
        _VergeColor ("Grass Verge", Color) = (0.58, 0.80, 0.42, 1)
        _OutlineColor ("Cartoon Outline", Color) = (0.30, 0.30, 0.42, 1)
        _LineColor ("Road Lines", Color) = (1.0, 0.90, 0.55, 1)
        _CrosswalkColor ("Crosswalk and Stop Lines", Color) = (0.98, 0.98, 0.98, 1)
        _Saturation ("Saturation", Range(0, 2)) = 1.1

        [Header(Cartoon Look)]
        _OutlineStrength ("Outline Strength", Range(0, 1)) = 0.55
        _OutlineWidth ("Outline Width (m)", Range(0.01, 0.2)) = 0.07
        _Speckle ("Speckle And Tufts", Range(0, 1)) = 0.6
        _SidewalkTile ("Sidewalk Slab Size (m)", Range(0.3, 3)) = 1.0

        [Header(Road Markings)]
        [Toggle] _CenterLine ("Dashed Center Line", Float) = 1
        [Toggle] _EdgeLines ("Edge Lines", Float) = 1
        _LineWidth ("Line Width", Range(0.05, 0.5)) = 0.14
        _EdgeInset ("Edge Line Distance From Curb", Range(0.2, 1.2)) = 0.45
        _DashLength ("Dash Length", Range(0.2, 4)) = 1.2
        _DashGap ("Dash Gap", Range(0.2, 4)) = 1.0

        [Header(Crosswalks)]
        [Toggle] _Crosswalks ("Crosswalks At Junctions", Float) = 1
        [Toggle] _StopLines ("Stop Lines At Junctions", Float) = 1
        [Toggle] _MidBlockCrosswalk ("Crosswalk On Straight Tiles", Float) = 0
        _CrosswalkWidth ("Crosswalk Width", Range(0.8, 5)) = 2.0
        _CrosswalkOffset ("Crosswalk Distance From Junction", Range(0, 4)) = 1.6
        _StripePeriod ("Zebra Stripe Period", Range(0.3, 2)) = 0.8

        [Header(Stylized Lighting)]
        _LightColorInfluence ("Sun Color Influence", Range(0, 1)) = 0.7
        _ShadowColor ("Shade Tint", Color) = (0.66, 0.68, 0.86, 1)
        _Wrap ("Light Wrap", Range(0, 1)) = 0.5
        _ShadeThreshold ("Shade Threshold", Range(0, 1)) = 0.35
        _ShadeSoftness ("Shade Softness", Range(0.01, 0.6)) = 0.25
        _ShadowStrength ("Received Shadow Strength", Range(0, 1)) = 0.6
        _AmbientInfluence ("Ambient Influence", Range(0, 1)) = 0.5
        _SSAOInfluence ("URP SSAO Influence", Range(0, 1)) = 0.5

        [Header(Day Night)]
        _NightAmount ("Night Amount (local)", Range(0, 1)) = 0
        [Toggle] _UseGlobalNight ("Use Global _TownNightAmount", Float) = 0
        _NightTint ("Night Tint", Color) = (0.70, 0.76, 1.0, 1)
        _LineGlow ("Paint Glow At Night", Range(0, 1)) = 0.15
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
            "UniversalMaterialType" = "Unlit"
        }
        LOD 200

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        float _TownNightAmount;   // optional global (Shader.SetGlobalFloat)

        CBUFFER_START(UnityPerMaterial)
            float4 _MeshSize;
            float _ArmN, _ArmE, _ArmS, _ArmW;
            float _RoadWidth, _CurbWidth, _SidewalkWidth, _CornerRadius, _Fillet;

            float4 _AsphaltColor, _AsphaltAlt, _CurbColor, _SidewalkColor, _VergeColor;
            float4 _OutlineColor, _LineColor, _CrosswalkColor;
            float _Saturation;

            float _OutlineStrength, _OutlineWidth, _Speckle, _SidewalkTile;

            float _CenterLine, _EdgeLines, _LineWidth, _EdgeInset, _DashLength, _DashGap;
            float _Crosswalks, _StopLines, _MidBlockCrosswalk, _CrosswalkWidth, _CrosswalkOffset, _StripePeriod;

            float _LightColorInfluence;
            float4 _ShadowColor;
            float _Wrap, _ShadeThreshold, _ShadeSoftness, _ShadowStrength, _AmbientInfluence, _SSAOInfluence;

            float _NightAmount, _UseGlobalNight;
            float4 _NightTint;
            float _LineGlow;
        CBUFFER_END

        float Hash21(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

        float VNoise(float2 p)
        {
            float2 ip = floor(p);
            float2 f = frac(p);
            f = f * f * (3.0 - 2.0 * f);
            float a = Hash21(ip);
            float b = Hash21(ip + float2(1, 0));
            float c = Hash21(ip + float2(0, 1));
            float d = Hash21(ip + float2(1, 1));
            return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
        }

        float SdBox(float2 p, float2 b)
        {
            float2 d = abs(p) - b;
            return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
        }

        float SdRoundBox(float2 p, float2 b, float r)
        {
            float2 d = abs(p) - b + r;
            return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
        }

        float SMin(float a, float b, float k)
        {
            float h = max(k - abs(a - b), 0.0) / k;
            return min(a, b) - h * h * k * 0.25;
        }

        // 1 inside the shape (sd < 0), one pixel of anti-aliasing
        float Fill(float sd, float px) { return 1.0 - smoothstep(-px, px, sd); }
        ENDHLSL

        // ------------------------------------------------------------------
        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }
            Cull [_Cull]
            ZWrite On

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment Frag

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fragment _ _SCREEN_SPACE_OCCLUSION
            #pragma multi_compile_fog
            #pragma multi_compile_instancing

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS   : TEXCOORD1;
                float3 positionOS : TEXCOORD2;
                float3 normalOS   : TEXCOORD3;
                float3 scale      : TEXCOORD4;
                float  fogFactor  : TEXCOORD5;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            Varyings Vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);

                VertexPositionInputs p = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.positionOS = v.positionOS.xyz;
                o.normalOS = v.normalOS;
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                o.scale = float3(length(UNITY_MATRIX_M._m00_m10_m20),
                                 length(UNITY_MATRIX_M._m01_m11_m21),
                                 length(UNITY_MATRIX_M._m02_m12_m22));
                o.fogFactor = ComputeFogFactor(p.positionCS.z);
                return o;
            }

            void ShadeRoad(Varyings i, float px, float night, out float3 albedo, out float3 emission)
            {
                emission = 0;

                // sides/bottom of a cube used as a base plate
                if (normalize(i.normalOS).y < 0.5)
                {
                    albedo = _VergeColor.rgb * 0.6;
                    return;
                }

                float3 sc = i.scale;
                float2 q = float2(i.positionOS.x * sc.x, i.positionOS.z * sc.z);   // meters from tile center
                float rw = _RoadWidth * 0.5;
                float farLen = max(_MeshSize.x * sc.x, _MeshSize.z * sc.z) * 2.0 + 20.0;
                float armCount = _ArmN + _ArmE + _ArmS + _ArmW;

                // ---------- road shape (signed distance, negative = on the road) ----------
                float dCore = SdRoundBox(q, float2(rw, rw), min(_CornerRadius, rw));
                float dN = _ArmN > 0.5 ? SdBox(q - float2(0, farLen * 0.5), float2(rw, farLen * 0.5)) : 1000.0;
                float dS = _ArmS > 0.5 ? SdBox(q + float2(0, farLen * 0.5), float2(rw, farLen * 0.5)) : 1000.0;
                float dE = _ArmE > 0.5 ? SdBox(q - float2(farLen * 0.5, 0), float2(farLen * 0.5, rw)) : 1000.0;
                float dW = _ArmW > 0.5 ? SdBox(q + float2(farLen * 0.5, 0), float2(farLen * 0.5, rw)) : 1000.0;

                float dHard = min(min(dCore, dN), min(dS, min(dE, dW)));        // exact: used for center line

                // smooth union of the outside distances -> rounded inner corners at junctions
                float k = max(_Fillet, 0.001);
                float dSoft = SMin(max(dCore, 0.0), max(dN, 0.0), k);
                dSoft = SMin(dSoft, max(dS, 0.0), k);
                dSoft = SMin(dSoft, max(dE, 0.0), k);
                dSoft = SMin(dSoft, max(dW, 0.0), k);
                float d = min(dHard, dSoft);

                float curbW = _CurbWidth;
                float walkEnd = curbW + _SidewalkWidth;
                float inRoad = Fill(d, px);
                float inCurb = Fill(d - curbW, px);
                float inWalk = Fill(d - walkEnd, px);

                // ---------- surfaces ----------
                float grassNoise = VNoise(q * 0.18);
                float3 verge = _VergeColor.rgb * (1.0 + (grassNoise - 0.5) * 0.12
                               + (step(0.5, frac(q.x / 1.8)) - 0.5) * 0.03);
                float tuft = step(0.97, Hash21(floor(q * 6.0))) * _Speckle;
                verge = lerp(verge, verge * 1.18, tuft * 0.7);

                float2 g = abs(frac(q / max(_SidewalkTile, 0.1)) - 0.5);
                float tileLine = smoothstep(0.46, 0.5, max(g.x, g.y));
                float3 walk = _SidewalkColor.rgb * (1.0 - 0.08 * tileLine) * (1.0 + (VNoise(q * 0.5) - 0.5) * 0.05);

                float3 asph = lerp(_AsphaltColor.rgb, _AsphaltAlt.rgb, smoothstep(0.35, 0.65, VNoise(q * 0.25)) * 0.6);
                asph *= 1.0 + step(0.985, Hash21(floor(q * 7.0))) * _Speckle * 0.15;

                float3 col = verge;
                col = lerp(col, walk, inWalk);
                col = lerp(col, _CurbColor.rgb, inCurb);
                col = lerp(col, asph, inRoad);

                // ---------- road markings ----------
                float halfLine = _LineWidth * 0.5;
                float edgeLine = Fill(abs(d + _EdgeInset) - halfLine, px) * _EdgeLines;

                // dashed center line (straight, corner, dead end). Not on junctions.
                float centerOn = (armCount > 0.5 && armCount < 2.5) ? 1.0 : 0.0;
                float period = _DashLength + _DashGap;
                float along = abs(q.x) > abs(q.y) ? q.x : q.y;
                float dash = 1.0 - smoothstep(_DashLength / period - 0.01, _DashLength / period + 0.01, frac(along / period));
                float centerLine = Fill(abs(dHard + rw) - halfLine, px) * dash * centerOn * _CenterLine;

                // crosswalks + stop lines at junctions (3 or 4 arms)
                float junction = armCount > 2.5 ? 1.0 : 0.0;
                float cwW = _CrosswalkWidth;
                float hw2 = cwW * 0.5;
                float off = rw + _CrosswalkOffset;
                float stripeX = step(0.5, frac(q.x / _StripePeriod));
                float stripeZ = step(0.5, frac(q.y / _StripePeriod));
                float insideX = Fill(abs(q.x) - (rw - 0.15), px);
                float insideZ = Fill(abs(q.y) - (rw - 0.15), px);

                float cN = Fill(abs((q.y - off) - hw2) - hw2, px) * _ArmN;
                float cS = Fill(abs((-q.y - off) - hw2) - hw2, px) * _ArmS;
                float cE = Fill(abs((q.x - off) - hw2) - hw2, px) * _ArmE;
                float cW = Fill(abs((-q.x - off) - hw2) - hw2, px) * _ArmW;
                float crossMask = max(max(cN, cS) * insideX * stripeX, max(cE, cW) * insideZ * stripeZ)
                                  * _Crosswalks * junction;

                float stopOff = off + cwW + 0.35;
                float sN = Fill(abs((q.y - stopOff)) - 0.12, px) * _ArmN;
                float sS = Fill(abs((-q.y - stopOff)) - 0.12, px) * _ArmS;
                float sE = Fill(abs((q.x - stopOff)) - 0.12, px) * _ArmE;
                float sW = Fill(abs((-q.x - stopOff)) - 0.12, px) * _ArmW;
                float stopMask = max(max(sN, sS) * insideX, max(sE, sW) * insideZ) * _StopLines * junction;

                // crosswalk in the middle of straight tiles
                float straightNS = (_ArmN * _ArmS > 0.5 && armCount < 2.5) ? 1.0 : 0.0;
                float straightEW = (_ArmE * _ArmW > 0.5 && armCount < 2.5) ? 1.0 : 0.0;
                float midZoneNS = straightNS * Fill(abs(q.y) - hw2, px) * insideX;
                float midZoneEW = straightEW * Fill(abs(q.x) - hw2, px) * insideZ;
                float midMask = max(midZoneNS * stripeX, midZoneEW * stripeZ) * _MidBlockCrosswalk;
                centerLine *= 1.0 - saturate(max(midZoneNS, midZoneEW) * _MidBlockCrosswalk);

                float paintMask = saturate(max(edgeLine, centerLine)) * inRoad;
                float whiteMask = saturate(max(max(crossMask, stopMask), midMask)) * inRoad;
                col = lerp(col, _LineColor.rgb, paintMask);
                col = lerp(col, _CrosswalkColor.rgb, whiteMask);

                // cartoon outlines between the zones
                float ow = _OutlineWidth * 0.5;
                float ol = max(max(Fill(abs(d) - ow, px), Fill(abs(d - curbW) - ow, px)),
                               Fill(abs(d - walkEnd) - ow, px));
                col = lerp(col, _OutlineColor.rgb, ol * _OutlineStrength);

                // painted lines faintly glow at night (reflective paint)
                emission = (_LineColor.rgb * paintMask + _CrosswalkColor.rgb * whiteMask) * (_LineGlow * night);

                albedo = col;
            }

            half4 Frag(Varyings i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);

                float3 N = normalize(i.normalWS);
                float px = max(length(fwidth(i.positionWS)), 1e-4);
                float night = lerp(_NightAmount, _TownNightAmount, _UseGlobalNight);

                float3 albedo, emission;
                ShadeRoad(i, px, night, albedo, emission);

                float lum = dot(albedo, float3(0.2126, 0.7152, 0.0722));
                albedo = lerp(lum.xxx, albedo, _Saturation);

                float4 shadowCoord = TransformWorldToShadowCoord(i.positionWS);
                Light mainLight = GetMainLight(shadowCoord);
                float NdotL = dot(N, mainLight.direction);
                float wrap = saturate((NdotL + _Wrap) / (1.0 + _Wrap));
                float ramp = smoothstep(_ShadeThreshold - _ShadeSoftness, _ShadeThreshold + _ShadeSoftness, wrap);
                float lit = ramp * lerp(1.0, mainLight.shadowAttenuation, _ShadowStrength);

                float3 lightCol = lerp(1.0.xxx, mainLight.color, _LightColorInfluence);
                float3 ambient = SampleSH(N);
                float3 shadeCol = _ShadowColor.rgb * lerp(1.0.xxx, saturate(ambient * 2.0), _AmbientInfluence);
                float3 lighting = lerp(shadeCol, lightCol, lit);

                #if defined(_SCREEN_SPACE_OCCLUSION)
                    AmbientOcclusionFactor aoF = GetScreenSpaceAmbientOcclusion(GetNormalizedScreenSpaceUV(i.positionCS));
                    lighting *= lerp(1.0, aoF.indirectAmbientOcclusion, _SSAOInfluence);
                #endif

                lighting *= lerp(1.0.xxx, _NightTint.rgb, night);

                float3 color = albedo * lighting + emission;
                color = MixFog(color, i.fogFactor);
                return half4(color, 1.0);
            }
            ENDHLSL
        }

        // Depth passes so the road works with depth priming and SSAO. (No shadow caster: a road plane doesn't cast shadows.)
        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }
            ZWrite On
            ColorMask R
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex DepthVert
            #pragma fragment DepthFrag
            #pragma multi_compile_instancing

            struct Attributes
            {
                float4 positionOS : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            struct Varyings { float4 positionCS : SV_POSITION; };

            Varyings DepthVert(Attributes v)
            {
                Varyings o;
                UNITY_SETUP_INSTANCE_ID(v);
                o.positionCS = TransformObjectToHClip(v.positionOS.xyz);
                return o;
            }
            half DepthFrag(Varyings i) : SV_Target { return 0; }
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode" = "DepthNormals" }
            ZWrite On
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex DNVert
            #pragma fragment DNFrag
            #pragma multi_compile_instancing
            #pragma multi_compile_fragment _ _GBUFFER_NORMALS_OCT

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 normalWS   : TEXCOORD0;
            };

            Varyings DNVert(Attributes v)
            {
                Varyings o;
                UNITY_SETUP_INSTANCE_ID(v);
                o.positionCS = TransformObjectToHClip(v.positionOS.xyz);
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                return o;
            }

            half4 DNFrag(Varyings i) : SV_Target
            {
                float3 n = normalize(i.normalWS);
                #if defined(_GBUFFER_NORMALS_OCT)
                    float2 oct = PackNormalOctQuadEncode(n);
                    float2 remapped = saturate(oct * 0.5 + 0.5);
                    return half4(PackFloat2To888(remapped), 0.0);
                #else
                    return half4(n, 0.0);
                #endif
            }
            ENDHLSL
        }
    }

    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}