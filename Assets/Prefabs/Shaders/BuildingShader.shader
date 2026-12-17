// Stylized Procedural Block  -  Unity 6 (6000.x) / URP 17.x
// One shader, three modes (set "Surface Kind"):
//   Facade  : put on a Cube. Draws floors, windows, door, awning, trim, plinth, parapet and roof. Needs NO texture.
//   ACUnit  : put on a small Cube on the roof. Louvered sides + spinning fan on top.
//   Street  : put on a Plane/Quad/flat Cube. Road, dashed lines, curbs, sidewalk tiles, optional crosswalk.
//   Lot     : put on a flat Cube UNDER a building. Base plate with a road ring, curb, sidewalk, lawn and front path.
// Cheap: no texture samples, no loops, SRP Batcher + GPU instancing compatible, real shadows and depth.

Shader "Stylized/Procedural Block"
{
    Properties
    {
        [KeywordEnum(Facade, ACUnit, Street, Lot)] _Kind ("Surface Kind", Float) = 0
        [Enum(UnityEngine.Rendering.CullMode)] _Cull ("Cull", Float) = 2
        _Saturation ("Saturation", Range(0, 2)) = 1.1

        [Header(Mesh Info for Facade and ACUnit)]
        _MeshSize ("Mesh Size XYZ (Unity Cube = 1,1,1)", Vector) = (1, 1, 1, 0)
        _BottomY ("Mesh Bottom Y (Unity Cube = -0.5, pivot at base = 0)", Float) = -0.5

        [Header(Stylized Lighting)]
        _LightColorInfluence ("Sun Color Influence", Range(0, 1)) = 0.7
        _ShadowColor ("Shade Tint", Color) = (0.62, 0.64, 0.82, 1)
        _Wrap ("Light Wrap", Range(0, 1)) = 0.5
        _ShadeThreshold ("Shade Threshold", Range(0, 1)) = 0.35
        _ShadeSoftness ("Shade Softness", Range(0.01, 0.6)) = 0.25
        _ShadowStrength ("Cast Shadow Strength", Range(0, 1)) = 0.6
        _AmbientInfluence ("Ambient Influence", Range(0, 1)) = 0.5
        _AOStrength ("Fake AO Strength", Range(0, 1)) = 0.7
        _AOColor ("AO Tint", Color) = (0.60, 0.58, 0.72, 1)
        _AOHeight ("Ground AO Height (m)", Range(0.1, 4)) = 1.2
        _TopLightColor ("Roof Top-Light Color", Color) = (1, 0.96, 0.85, 1)
        _TopLightIntensity ("Roof Top-Light Intensity", Range(0, 1)) = 0.2
        _RimColor ("Rim Color", Color) = (1, 0.95, 0.85, 1)
        _RimIntensity ("Rim Intensity", Range(0, 1)) = 0.1
        _RimPower ("Rim Power", Range(0.5, 8)) = 3.0

        [Header(Per Building Variation)]
        _VarAmount ("Tint Variation Amount", Range(0, 1)) = 0.5
        _VarTintA ("Variation Tint A", Color) = (1, 1, 1, 1)
        _VarTintB ("Variation Tint B", Color) = (1, 0.94, 0.88, 1)
        _VarValue ("Brightness Variation", Range(0, 0.2)) = 0.04

        [Header(Day Night)]
        _NightAmount ("Night Amount (local)", Range(0, 1)) = 0
        [Toggle] _UseGlobalNight ("Use Global _TownNightAmount", Float) = 0
        _NightTint ("Night Tint", Color) = (0.72, 0.78, 1.0, 1)

        [Header(FACADE Colors)]
        _WallColor ("Wall", Color) = (0.93, 0.88, 0.74, 1)
        _TrimColor ("Trim (floor bands, sills, parapet)", Color) = (0.97, 0.95, 0.88, 1)
        _PlinthColor ("Plinth (base)", Color) = (0.45, 0.45, 0.62, 1)
        _RoofColor ("Roof Surface", Color) = (0.42, 0.44, 0.6, 1)
        _ParapetCapColor ("Roof Edge Cap", Color) = (0.97, 0.95, 0.88, 1)

        [Header(FACADE Layout in meters)]
        _FloorHeight ("Target Floor Height", Range(1.5, 6)) = 3.0
        _WindowSpacing ("Target Window Spacing", Range(1, 6)) = 2.4
        _WindowWidth ("Window Width", Range(0.3, 3)) = 1.1
        _WindowHeight ("Window Height", Range(0.3, 3)) = 1.4
        _WindowCenter ("Window Height In Floor", Range(0.3, 0.8)) = 0.55
        _FrameWidth ("Frame Width", Range(0.01, 0.2)) = 0.07
        _MullionWidth ("Mullion Width", Range(0.005, 0.08)) = 0.025
        _BandHeight ("Floor Band Height", Range(0, 0.4)) = 0.12
        _PlinthHeight ("Plinth Height", Range(0, 1.5)) = 0.5
        _ParapetHeight ("Top Trim Height", Range(0, 1)) = 0.35
        _ParapetWidth ("Roof Edge Width", Range(0.05, 1)) = 0.3

        [Header(FACADE Depth and Relief)]
        _WindowRecess ("Window Recess Depth (m)", Range(0, 0.5)) = 0.2
        _ReliefStrength ("Ledge, Cornice and Roof-Edge Shadows", Range(0, 1)) = 0.7
        _QuoinWidth ("Corner Stone Blocks Width (0 = off)", Range(0, 1)) = 0.4

        [Header(FACADE Glass and Windows)]
        _FrameColor ("Frame", Color) = (0.96, 0.95, 0.9, 1)
        _GlassTop ("Glass Top (day)", Color) = (0.62, 0.82, 0.95, 1)
        _GlassBottom ("Glass Bottom (day)", Color) = (0.42, 0.62, 0.85, 1)
        _GlassNight ("Glass (night, unlit)", Color) = (0.15, 0.2, 0.38, 1)
        [HDR] _WindowColorA ("Lit Window A (warm yellow)", Color) = (1.6, 1.15, 0.45, 1)
        [HDR] _WindowColorB ("Lit Window B (orange)", Color) = (1.6, 0.7, 0.25, 1)
        _WindowIntensity ("Window Glow Intensity", Range(0, 4)) = 1.2
        _DayEmission ("Daytime Glow Fraction", Range(0, 1)) = 0
        _LitFraction ("Fraction Of Windows Lit", Range(0, 1)) = 0.65
        _FlickerAmount ("Glow Flicker", Range(0, 0.5)) = 0
        _FlickerSpeed ("Flicker Speed", Range(0, 10)) = 3

        [Header(FACADE Door and Awning on the front face)]
        _DoorColor ("Door", Color) = (0.38, 0.4, 0.62, 1)
        _DoorWidth ("Door Width", Range(0.5, 2.5)) = 1.1
        _DoorHeight ("Door Height", Range(1.2, 3)) = 2.1
        [Enum(Left, 0, Right, 1)] _DoorEvenSide ("Door Cell When Column Count Is Even", Float) = 1
        [Toggle] _AwningOn ("Shop Awning", Float) = 0
        _AwningColorA ("Awning Stripe A", Color) = (0.25, 0.7, 0.3, 1)
        _AwningColorB ("Awning Stripe B", Color) = (0.97, 0.95, 0.88, 1)
        _AwningStripe ("Awning Stripe Width", Range(0.1, 1.5)) = 0.4

        [Header(FACADE Rain Pipe)]
        [Toggle] _PipeOn ("Rain Pipe", Float) = 1
        [Enum(Left, 0, Right, 1, Both, 2)] _PipeSide ("Pipe Side", Float) = 1
        [Toggle] _PipeAllFaces ("Pipe On All Faces", Float) = 0
        _PipeColor ("Pipe", Color) = (0.55, 0.57, 0.72, 1)
        _PipeWidth ("Pipe Width", Range(0.05, 0.4)) = 0.16
        _PipeInset ("Pipe Distance From Corner", Range(0.1, 1.0)) = 0.35

        [Header(FACADE Flower Boxes)]
        _FlowerFraction ("Fraction Of Windows With Flowers", Range(0, 1)) = 0.5
        _PlanterColor ("Planter", Color) = (0.78, 0.42, 0.3, 1)
        _FoliageColor ("Foliage", Color) = (0.3, 0.68, 0.3, 1)
        _FlowerColorA ("Flower A", Color) = (1, 0.45, 0.6, 1)
        _FlowerColorB ("Flower B", Color) = (1, 0.85, 0.3, 1)
        _FlowerColorC ("Flower C", Color) = (0.97, 0.97, 1, 1)
        _FlowerSway ("Flower Sway", Range(0, 0.05)) = 0.015

        [Header(FACADE Animated Windows)]
        _CurtainFraction ("Fraction Of Windows With Curtains", Range(0, 1)) = 0.5
        _CurtainColorA ("Curtain A", Color) = (0.95, 0.75, 0.8, 1)
        _CurtainColorB ("Curtain B", Color) = (0.75, 0.85, 0.95, 1)
        _CurtainSway ("Curtain Sway", Range(0, 1)) = 0.5
        _TVFraction ("Fraction Of Lit Windows With TV Glow", Range(0, 1)) = 0.12
        [HDR] _TVColor ("TV Glow Color", Color) = (0.5, 0.8, 1.6, 1)
        _ToggleRate ("Lights Switching Rate (0 = static)", Range(0, 0.2)) = 0.03

        [Header(FACADE Painted Roof Air Conditioners)]
        [IntRange] _RoofACCount ("Roof AC Count", Range(0, 3)) = 1
        _RoofACSize ("Roof AC Size", Range(0.5, 2)) = 1.0

        [Header(ACUNIT)]
        _ACBody ("Body", Color) = (0.86, 0.88, 0.92, 1)
        _ACDark ("Grille Dark", Color) = (0.3, 0.32, 0.42, 1)
        _ACLight ("Grille Light", Color) = (0.95, 0.96, 1, 1)
        _ACLouverCount ("Louver Count", Range(2, 20)) = 8
        _ACBlades ("Fan Blades", Range(2, 8)) = 4
        _ACFanSpeed ("Fan Speed", Range(0, 2)) = 0.3

        [Header(STREET)]
        [Toggle] _StreetAlongZ ("Street Runs Along Z (off = along X)", Float) = 1
        _RoadWidth ("Road Width (m)", Float) = 6
        _SidewalkWidth ("Sidewalk Width (m)", Float) = 2
        _SidewalkTile ("Sidewalk Tile Size", Range(0.3, 3)) = 1.0
        _AsphaltColor ("Asphalt", Color) = (0.38, 0.4, 0.52, 1)
        _SidewalkColor ("Sidewalk", Color) = (0.82, 0.78, 0.7, 1)
        _CurbColor ("Curb", Color) = (0.93, 0.9, 0.82, 1)
        _GroundColor ("Ground Beyond Sidewalk", Color) = (0.55, 0.78, 0.42, 1)
        _LineColor ("Road Lines", Color) = (0.98, 0.93, 0.7, 1)
        _LineWidth ("Line Width", Range(0.05, 0.5)) = 0.15
        _DashLength ("Dash Length", Range(0.2, 4)) = 1.2
        _DashGap ("Dash Gap", Range(0.2, 4)) = 1.0
        [Toggle] _Crosswalk ("Crosswalk", Float) = 0
        _CrosswalkPos ("Crosswalk Position Along Street", Float) = 0
        _CrosswalkWidth ("Crosswalk Width", Range(0.5, 5)) = 2.0

        [Header(LOT TILE  street around a building)]
        _PlateSideColor ("Plate Side", Color) = (0.62, 0.72, 0.80, 1)
        _PlateRimColor ("Plate Rim (outer edge)", Color) = (0.88, 0.86, 0.80, 1)
        _LawnColor ("Lawn", Color) = (0.55, 0.78, 0.42, 1)
        _PathColor ("Front Path", Color) = (0.90, 0.84, 0.70, 1)
        _PlateRim ("Plate Rim Width (m)", Range(0, 2)) = 0.4
        _LotRoadWidth ("Road Width (m)", Range(1, 12)) = 4.5
        _LotCurbWidth ("Curb Width (m)", Range(0.05, 1)) = 0.25
        _LotSidewalkWidth ("Sidewalk Width (m)", Range(0.5, 6)) = 2.0
        _LotCorner ("Inner Corner Roundness (m)", Range(0, 10)) = 3.0
        [Toggle] _LotCenterLine ("Road Center Line", Float) = 1
        [Toggle] _LotPath ("Front Path To Door", Float) = 1
        _PathWidth ("Path Width (m)", Range(0.5, 4)) = 1.4
        _PathOffsetX ("Path Offset X (m)", Float) = 0
        _Footprint ("Building Footprint: Width, Depth, OffsetX, OffsetZ (m)", Vector) = (8, 8, 0, 0)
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
            float _Saturation;
            float4 _MeshSize;
            float _BottomY;

            float _LightColorInfluence;
            float4 _ShadowColor;
            float _Wrap, _ShadeThreshold, _ShadeSoftness, _ShadowStrength, _AmbientInfluence;
            float _AOStrength;
            float4 _AOColor;
            float _AOHeight;
            float4 _TopLightColor;
            float _TopLightIntensity;
            float4 _RimColor;
            float _RimIntensity, _RimPower;

            float _VarAmount;
            float4 _VarTintA, _VarTintB;
            float _VarValue;

            float _NightAmount, _UseGlobalNight;
            float4 _NightTint;

            float4 _WallColor, _TrimColor, _PlinthColor, _RoofColor, _ParapetCapColor;
            float _FloorHeight, _WindowSpacing, _WindowWidth, _WindowHeight, _WindowCenter;
            float _FrameWidth, _MullionWidth, _BandHeight, _PlinthHeight, _ParapetHeight, _ParapetWidth;
            float _WindowRecess, _ReliefStrength, _QuoinWidth;

            float4 _FrameColor, _GlassTop, _GlassBottom, _GlassNight, _WindowColorA, _WindowColorB;
            float _WindowIntensity, _DayEmission, _LitFraction, _FlickerAmount, _FlickerSpeed;

            float4 _DoorColor;
            float _DoorWidth, _DoorHeight, _AwningOn, _DoorEvenSide;
            float4 _AwningColorA, _AwningColorB;
            float _AwningStripe;

            float _PipeOn, _PipeSide, _PipeAllFaces, _PipeWidth, _PipeInset;
            float4 _PipeColor;
            float _FlowerFraction, _FlowerSway;
            float4 _PlanterColor, _FoliageColor, _FlowerColorA, _FlowerColorB, _FlowerColorC;
            float _CurtainFraction, _CurtainSway, _TVFraction, _ToggleRate;
            float4 _CurtainColorA, _CurtainColorB, _TVColor;
            float _RoofACCount, _RoofACSize;

            float4 _ACBody, _ACDark, _ACLight;
            float _ACLouverCount, _ACBlades, _ACFanSpeed;

            float _StreetAlongZ, _RoadWidth, _SidewalkWidth, _SidewalkTile;
            float4 _AsphaltColor, _SidewalkColor, _CurbColor, _GroundColor, _LineColor;
            float _LineWidth, _DashLength, _DashGap, _Crosswalk, _CrosswalkPos, _CrosswalkWidth;

            float4 _PlateSideColor, _PlateRimColor, _LawnColor, _PathColor;
            float _PlateRim, _LotRoadWidth, _LotCurbWidth, _LotSidewalkWidth, _LotCorner;
            float _LotCenterLine, _LotPath, _PathWidth, _PathOffsetX;
            float4 _Footprint;
        CBUFFER_END

        float Hash21(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
        float Hash31(float3 p) { return frac(sin(dot(p, float3(127.1, 311.7, 74.7))) * 43758.5453); }

        float SdRoundBox(float2 p, float2 b, float r)
        {
            float2 d = abs(p) - b + r;
            return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
        }

        // 1 inside shape (sd < 0), smooth edge of one pixel width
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
            #pragma shader_feature_local_fragment _KIND_FACADE _KIND_ACUNIT _KIND_STREET _KIND_LOT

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
                float3 scale      : TEXCOORD4;   // object scale (so facades tile in meters)
                float  seed       : TEXCOORD5;   // per-object random
                float  fogFactor  : TEXCOORD6;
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
                float3 objPos = UNITY_MATRIX_M._m03_m13_m23;
                o.seed = Hash21(objPos.xz + objPos.y);
                o.fogFactor = ComputeFogFactor(p.positionCS.z);
                return o;
            }

            // ============================== FACADE ==============================
            float RoofEdge(float2 q, float W, float D) { return min(min(q.x, W - q.x), min(q.y, D - q.y)); }

            void ShadeFacade(Varyings i, float px, float night, float3 viewDirWS, out float3 albedo, out float3 emission, out float ao)
            {
                emission = 0;
                ao = 1;
                float3 nOS = normalize(i.normalOS);
                float3 sc = i.scale;
                float3 ms = _MeshSize.xyz;
                float H = ms.y * sc.y;
                float v = (i.positionOS.y - _BottomY) * sc.y;

                // ---------- roof (top face) ----------
                if (nOS.y > 0.5)
                {
                    float W = ms.x * sc.x;
                    float D = ms.z * sc.z;
                    float ut = W * 0.5 + i.positionOS.x * sc.x;
                    float vt = D * 0.5 + i.positionOS.z * sc.z;
                    float edge = min(min(ut, W - ut), min(vt, D - vt));
                    float checker = abs(step(0.5, frac(ut * 0.8)) - step(0.5, frac(vt * 0.8)));
                    albedo = _RoofColor.rgb * (1.0 - 0.05 * checker);
                    float cap = 1.0 - smoothstep(_ParapetWidth - px, _ParapetWidth + px, edge);
                    albedo = lerp(albedo, _ParapetCapColor.rgb, cap);
                    float inner = lerp(0.8, 1.0, smoothstep(_ParapetWidth, _ParapetWidth + 0.6, edge));
                    ao = lerp(inner, 1.0, cap);

                    // the raised roof edge throws a soft shadow onto the roof, away from the sun
                    float3 Lo = TransformWorldToObjectDir(_MainLightPosition.xyz);
                    float2 lDir = normalize(float2(Lo.x, Lo.z) + 1e-4);
                    float sLen = max(_ParapetHeight, 0.2) * length(float2(Lo.x, Lo.z)) / max(Lo.y, 0.25);
                    float2 tp = float2(ut, vt);
                    float capA = 1.0 - smoothstep(_ParapetWidth - px, _ParapetWidth + px, RoofEdge(tp + lDir * sLen * 0.5, W, D));
                    float capB = 1.0 - smoothstep(_ParapetWidth - px, _ParapetWidth + px, RoofEdge(tp + lDir * sLen, W, D));
                    float roofShadow = max(capA, capB) * (1.0 - cap) * _ReliefStrength;
                    albedo *= lerp(1.0, 0.72, roofShadow);

                    // painted rooftop air conditioners (fake drop shadow + spinning fan)
                    [unroll]
                    for (int k = 0; k < 3; k++)
                    {
                        float on = step(k + 0.5, _RoofACCount);
                        float2 c = float2(W, D) * float2(0.3 + 0.4 * frac(k * 0.618 + i.seed),
                                                         0.3 + 0.4 * frac(k * 0.37 + i.seed * 2.0));
                        float2 hs = float2(0.55, 0.4) * _RoofACSize;
                        float2 pp = float2(ut, vt) - c;
                        float shadowM = Fill(SdRoundBox(pp - float2(0.14, -0.14), hs, 0.05), px) * on;
                        float bodyM = Fill(SdRoundBox(pp, hs, 0.05), px) * on;
                        float fd = length(pp);
                        float fr = hs.y * 0.78;
                        float fanM = Fill(fd - fr, px) * on;
                        float ang = atan2(pp.y, pp.x) / 6.2832 + 0.5;
                        float blade = step(0.5, frac(ang * _ACBlades + _Time.y * _ACFanSpeed + k));
                        float3 fan = lerp(_ACDark.rgb, _ACLight.rgb, blade * 0.55);
                        fan = lerp(fan, _ACLight.rgb, Fill(fd - fr * 0.22, px));
                        albedo = lerp(albedo, albedo * 0.7, shadowM * (1.0 - bodyM));
                        albedo = lerp(albedo, _ACBody.rgb, bodyM);
                        albedo = lerp(albedo, fan, fanM);
                    }
                    return;
                }
                // ---------- bottom ----------
                if (nOS.y < -0.5)
                {
                    albedo = _PlinthColor.rgb;
                    return;
                }

                // ---------- side faces ----------
                bool xFace = abs(nOS.x) > abs(nOS.z);
                float W = xFace ? ms.z * sc.z : ms.x * sc.x;
                float u = W * 0.5 + (xFace ? i.positionOS.z * sc.z : i.positionOS.x * sc.x);
                float faceId = xFace ? (nOS.x > 0 ? 0.0 : 1.0) : (nOS.z > 0 ? 2.0 : 3.0);
                float front = (!xFace && nOS.z > 0) ? 1.0 : 0.0;   // the +Z face gets the door/awning

                float floorCount = max(1.0, round(H / max(_FloorHeight, 0.5)));
                float fh = H / floorCount;
                float cols = max(1.0, round(W / max(_WindowSpacing, 0.5)));
                float cw = W / cols;
                float fIdx = clamp(floor(v / fh), 0.0, floorCount - 1.0);
                float cIdx = clamp(floor(u / cw), 0.0, cols - 1.0);
                float fv = v - fIdx * fh;
                float fu = u - cIdx * cw;

                albedo = _WallColor.rgb * (1.0 + (Hash21(float2(fIdx, faceId + i.seed * 10.0)) - 0.5) * 0.04);

                // corner stone blocks (alternating widths, with mortar gaps)
                float eu = min(u, W - u);
                float bh = 0.6;
                float blockIdx = floor(v / bh);
                float qw = _QuoinWidth * (0.75 + 0.5 * step(0.5, frac(blockIdx * 0.5)));
                float qM = Fill(eu - qw, px) * step(0.001, _QuoinWidth);
                float bm = frac(v / bh) * bh;
                float qGap = 1.0 - smoothstep(0.0, 0.03, min(bm, bh - bm));
                albedo = lerp(albedo, _TrimColor.rgb * (0.96 - 0.12 * qGap), qM);

                // floor bands (between floors), plinth, top trim
                float band = Fill(fv - _BandHeight, px) * step(0.5, fIdx);
                albedo = lerp(albedo, _TrimColor.rgb, band);
                albedo = lerp(albedo, _PlinthColor.rgb, Fill(v - _PlinthHeight, px));
                albedo = lerp(albedo, _TrimColor.rgb, 1.0 - Fill(v - (H - _ParapetHeight), px));

                // relief: bright top edge on every ledge, soft shadow under ledges and under the top cornice
                float ledgeTop = (1.0 - smoothstep(0.0, px * 2.0, abs(fv - _BandHeight))) * step(0.5, fIdx);
                albedo = lerp(albedo, albedo * 1.12 + 0.03, ledgeTop * _ReliefStrength);
                float ledgeBelow = smoothstep(fh - 0.28, fh, fv) * step(fIdx, floorCount - 1.5);
                float corniceBelow = (1.0 - smoothstep(0.0, 0.35, (H - _ParapetHeight) - v)) * step(v, H - _ParapetHeight);
                ao *= 1.0 - 0.3 * _ReliefStrength * max(ledgeBelow, corniceBelow);

                // ---------- windows ----------
                float2 p = float2(fu - cw * 0.5, fv - fh * _WindowCenter);
                float2 hw = float2(min(_WindowWidth, cw * 0.85), min(_WindowHeight, fh * 0.75)) * 0.5;
                float sd = SdRoundBox(p, hw, 0.08);
                // The door replaces exactly ONE window cell on the front ground floor:
                //   odd column count  -> the middle cell (3 columns = center, 5 = center ...)
                //   even column count -> one of the two middle cells (2 columns = left or right)
                float isOdd = fmod(cols, 2.0);
                float doorCol = isOdd > 0.5 ? (cols - 1.0) * 0.5 : cols * 0.5 - 1.0 + _DoorEvenSide;
                float doorCenterU = (doorCol + 0.5) * cw;
                float doorW = min(_DoorWidth, cw * 0.9);
                float doorH = min(_DoorHeight, fh * 0.9);
                float doorZone = (front > 0.5 && fIdx < 0.5 && abs(cIdx - doorCol) < 0.5) ? 0.0 : 1.0;
                float winMask = Fill(sd, px) * doorZone;
                float glassMask = Fill(sd + _FrameWidth, px) * doorZone;

                // recessed glass: the glass layer shifts with the view direction (parallax),
                // and the gap between the opening and the glass shows the inner wall of the opening
                float3 tanU = TransformObjectToWorldDir(xFace ? float3(0, 0, 1) : float3(1, 0, 0));
                float3 upW = TransformObjectToWorldDir(float3(0, 1, 0));
                float3 nAx = TransformObjectToWorldDir(xFace ? float3(sign(nOS.x), 0, 0) : float3(0, 0, sign(nOS.z)));
                float vn = max(dot(viewDirWS, nAx), 0.25);
                float2 pg = p - float2(dot(viewDirWS, tanU), dot(viewDirWS, upW)) / vn * _WindowRecess;
                float glassInner = Fill(SdRoundBox(pg, hw, 0.08) + _FrameWidth, px);
                float glassVis = glassMask * glassInner;

                float mull = max(Fill(abs(pg.x) - _MullionWidth, px), Fill(abs(pg.y - hw.y * 0.15) - _MullionWidth, px));

                float h1 = Hash31(float3(cIdx, fIdx, faceId + i.seed * 37.0));
                float h2 = Hash31(float3(cIdx * 1.7 + 3.0, fIdx * 2.3 + 1.0, faceId + i.seed * 11.0));
                // lights occasionally switch on/off (cross-faded), phase differs per window
                float tx = _Time.y * _ToggleRate + h2 * 100.0;
                float tk = floor(tx);
                float onA = step(Hash31(float3(cIdx + tk * 3.17, fIdx, faceId + i.seed * 37.0)), _LitFraction);
                float onB = step(Hash31(float3(cIdx + (tk + 1.0) * 3.17, fIdx, faceId + i.seed * 37.0)), _LitFraction);
                float onF = lerp(onA, onB, smoothstep(0.9, 1.0, frac(tx)));
                float nightW = smoothstep(0.0, 0.2, night - h2 * 0.7);        // windows switch on one by one at dusk
                float glow = onF * lerp(_DayEmission, 1.0, nightW);
                float flicker = 1.0 + sin(_Time.y * _FlickerSpeed + h2 * 6.2831) * _FlickerAmount;

                float gv = saturate(0.5 + pg.y / (2.0 * max(hw.y, 0.01)));
                float3 glass = lerp(lerp(_GlassBottom.rgb, _GlassTop.rgb, gv), _GlassNight.rgb, night);

                float h3 = frac(h1 * 13.37 + h2 * 3.1);
                float h4 = frac(h2 * 9.17 + h1 * 5.3);

                albedo = lerp(albedo, _FrameColor.rgb, winMask);
                albedo = lerp(albedo, _TrimColor.rgb * 0.7, glassMask);   // inner side wall of the opening
                albedo = lerp(albedo, glass, glassVis);

                // swaying curtains: wavy inner edges + valance across the top
                float curtOn = step(h3, _CurtainFraction);
                float tt = _Time.y;
                float cwL = hw.x * (0.30 + 0.12 * _CurtainSway * sin(pg.y * 5.0 + tt * 1.2 + h2 * 6.28));
                float cwR = hw.x * (0.30 + 0.12 * _CurtainSway * sin(pg.y * 5.0 + tt * 1.0 + h1 * 6.28 + 2.0));
                float curL = Fill(pg.x - (-hw.x + cwL), px);
                float curR = Fill((hw.x - cwR) - pg.x, px);
                float valance = Fill(hw.y - 0.1 - pg.y, px);
                float curtainMask = saturate(max(max(curL, curR), valance)) * glassVis * curtOn;
                float3 curtCol = lerp(_CurtainColorA.rgb, _CurtainColorB.rgb, frac(h3 * 5.7))
                                 * (0.88 + 0.12 * sin(pg.x * 30.0 + pg.y * 2.0));
                albedo = lerp(albedo, curtCol, curtainMask);

                albedo = lerp(albedo, _FrameColor.rgb, glassVis * mull);

                // lit window color; some windows show a flickering TV glow
                float tvOn = step(h4, _TVFraction);
                float tvN = 0.65 + 0.35 * sin(tt * 7.0 + h2 * 30.0) * sin(tt * 3.1 + h1 * 20.0);
                float3 winCol = lerp(lerp(_WindowColorA.rgb, _WindowColorB.rgb, frac(h1 * 7.31)),
                                     _TVColor.rgb * tvN, tvOn);
                emission = winCol * glow * flicker * _WindowIntensity * glassVis * (1.0 - mull)
                           * (1.0 - 0.25 * curtainMask);

                // sill + soft recess shadow around window
                float sill = Fill(SdRoundBox(p - float2(0, -hw.y - 0.05), float2(hw.x + 0.1, 0.05), 0.0), px) * doorZone;
                albedo = lerp(albedo, _TrimColor.rgb, sill);
                float lintel = Fill(SdRoundBox(p - float2(0, hw.y + 0.09), float2(hw.x + 0.12, 0.06), 0.0), px) * doorZone;
                albedo = lerp(albedo, _TrimColor.rgb, lintel);
                float sillShadow = (1.0 - smoothstep(0.0, 0.22, (-hw.y - 0.1) - p.y)) * step(p.y, -hw.y - 0.1)
                                   * Fill(abs(p.x) - (hw.x + 0.1), px) * doorZone;
                ao *= 1.0 - 0.3 * _ReliefStrength * sillShadow;

                // flower box under the window, with swaying foliage and little flowers
                float flowerOn = step(frac(h1 * 5.17 + h2 * 2.3), _FlowerFraction) * doorZone
                                 * (1.0 - front * (fIdx < 0.5 ? 1.0 : 0.0) * _AwningOn);
                float boxTop = -hw.y + 0.10;
                float boxM = Fill(SdRoundBox(p - float2(0.0, boxTop - 0.12), float2(hw.x + 0.06, 0.12), 0.03), px) * flowerOn;
                float sway = sin(_Time.y * 1.6 + p.x * 6.0 + h2 * 6.28) * _FlowerSway;
                float bump = 0.05 + 0.05 * (sin(p.x * 26.0 + h1 * 10.0) * 0.5 + 0.5);
                float foliage = Fill(p.y - (boxTop + bump + sway), px)
                                * Fill(boxTop - 0.02 - p.y, px)
                                * Fill(abs(p.x) - (hw.x + 0.04), px) * flowerOn;
                float fx = p.x / 0.16;
                float fid = floor(fx);
                float jit = Hash21(float2(fid, h1 * 50.0));
                float2 fc = float2((frac(fx) - 0.5) * 0.16 + (jit - 0.5) * 0.03,
                                   p.y - (boxTop + 0.05 + jit * 0.06 + sway));
                float flowerM = Fill(length(fc) - 0.038, px) * Fill(abs(p.x) - (hw.x + 0.03), px) * flowerOn;
                float fpick = Hash21(float2(fid, h2 * 40.0));
                float3 flowerCol = fpick < 0.33 ? _FlowerColorA.rgb : (fpick < 0.66 ? _FlowerColorB.rgb : _FlowerColorC.rgb);
                albedo = lerp(albedo, _PlanterColor.rgb * (0.9 + 0.1 * step(0.5, frac(p.x * 7.0))), boxM);
                albedo = lerp(albedo, _FoliageColor.rgb * (0.85 + 0.3 * saturate(p.y - boxTop) * 4.0), foliage);
                albedo = lerp(albedo, flowerCol, flowerM);
                emission *= 1.0 - saturate(max(foliage, max(boxM, flowerM)));
                float halo = (1.0 - smoothstep(0.0, 0.2, sd)) * (1.0 - winMask) * doorZone;
                ao *= 1.0 - 0.3 * halo;

                // ---------- door (front, ground floor) ----------
                float frontGround = (front > 0.5 && fIdx < 0.5) ? 1.0 : 0.0;
                float2 dp = float2(u - doorCenterU, v - doorH * 0.5);
                float dsd = SdRoundBox(dp, float2(doorW * 0.5, doorH * 0.5), 0.06);
                float dOuter = Fill(dsd, px) * frontGround;
                float dInner = Fill(dsd + 0.07, px) * frontGround;
                float handle = Fill(length(dp - float2(doorW * 0.3, 0.0)) - 0.05, px) * frontGround;
                albedo = lerp(albedo, _FrameColor.rgb, dOuter);
                albedo = lerp(albedo, _DoorColor.rgb, dInner);
                albedo = lerp(albedo, _TrimColor.rgb, handle);
                ao *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.2, dsd)) * (1.0 - dOuter) * frontGround;

                // ---------- awning ----------
                float awBottom = doorH + 0.2;
                float awTop = awBottom + 0.5;
                float awM = Fill(awBottom - v, px) * Fill(v - awTop, px) * front * _AwningOn;   // 1 between bottom and top
                float stripes = step(0.5, frac(u / (_AwningStripe * 2.0)));
                albedo = lerp(albedo, lerp(_AwningColorA.rgb, _AwningColorB.rgb, stripes), awM);
                // soft shadow cast on the wall just below the awning
                ao *= 1.0 - 0.25 * front * _AwningOn * smoothstep(awBottom - 0.6, awBottom, v) * (1.0 - Fill(awBottom - v, px));

                // ---------- rain pipe ----------
                float pipeFace = (_PipeAllFaces > 0.5 || front > 0.5) ? 1.0 : 0.0;
                float uL = u - _PipeInset;
                float uR = u - (W - _PipeInset);
                float dPipe = _PipeSide < 0.5 ? uL : (_PipeSide < 1.5 ? uR : (abs(uL) < abs(uR) ? uL : uR));
                float pipeTop = H - _ParapetHeight;
                float halfPW = _PipeWidth * 0.5;
                float pipeAbove = Fill(v - pipeTop, px);                         // 1 below the top trim
                float pipeM = Fill(abs(dPipe) - halfPW, px) * pipeAbove;
                // wall brackets every 1.6 m
                float bracketD = abs(frac(v / 1.6) - 0.5) * 1.6;
                float bracketM = Fill(bracketD - 0.04, px) * Fill(abs(dPipe) - (halfPW + 0.04), px) * pipeAbove;
                // elbow foot near the ground
                float footM = Fill(SdRoundBox(float2(dPipe - 0.18, v - 0.2), float2(0.18, halfPW), 0.03), px);
                float tpipe = dPipe / max(halfPW, 0.001);
                float hi = saturate(1.0 - abs(tpipe + 0.3) * 1.2);
                float3 pipeCol = _PipeColor.rgb * (0.82 + 0.3 * hi);
                float pOn = pipeFace * _PipeOn;
                // soft contact shadow beside the pipe
                float pShadow = (1.0 - smoothstep(0.0, 0.18, abs(dPipe - 0.06) - halfPW)) * (1.0 - pipeM) * pipeAbove;
                ao *= 1.0 - 0.25 * pShadow * pOn;
                albedo = lerp(albedo, _PipeColor.rgb * 0.7, bracketM * pOn);
                albedo = lerp(albedo, pipeCol, saturate(max(pipeM, footM)) * pOn);

                // ground contact darkening
                ao *= lerp(0.7, 1.0, smoothstep(0.0, _AOHeight, v));
            }

            // ============================== AC UNIT =============================
            void ShadeAC(Varyings i, float px, out float3 albedo, out float3 emission, out float ao)
            {
                emission = 0;
                ao = 1;
                float3 nOS = normalize(i.normalOS);
                float3 sc = i.scale;
                float3 ms = _MeshSize.xyz;
                float W = ms.x * sc.x;
                float D = ms.z * sc.z;
                float H = ms.y * sc.y;
                float v = (i.positionOS.y - _BottomY) * sc.y;
                albedo = _ACBody.rgb;

                if (nOS.y > 0.5)
                {
                    float2 p = float2(i.positionOS.x * sc.x, i.positionOS.z * sc.z);
                    float r = min(W, D) * 0.40;
                    float d = length(p);
                    float ang = atan2(p.y, p.x) / 6.2832 + 0.5;
                    float blade = step(0.5, frac(ang * _ACBlades + _Time.y * _ACFanSpeed + i.seed));
                    float hub = Fill(d - r * 0.22, px);
                    float3 fan = lerp(_ACDark.rgb, _ACLight.rgb, blade * 0.55);
                    fan = lerp(fan, _ACLight.rgb, hub);
                    float inside = Fill(d - r, px);
                    float ring = inside * (1.0 - Fill(d - (r - 0.06), px));
                    albedo = lerp(albedo, fan, inside);
                    albedo = lerp(albedo, _ACLight.rgb, ring);
                    ao = lerp(1.0, 0.85, inside);
                    return;
                }

                bool xFace = abs(nOS.x) > abs(nOS.z);
                float sideW = xFace ? D : W;
                float uu = sideW * 0.5 + (xFace ? i.positionOS.z * sc.z : i.positionOS.x * sc.x);
                float margin = 0.07;
                float inset = step(margin, uu) * step(uu, sideW - margin) * step(margin + 0.05, v) * step(v, H - margin);
                float lv = frac(v / max(H, 0.01) * _ACLouverCount);
                float louver = smoothstep(0.35, 0.5, lv);
                albedo = lerp(albedo, lerp(_ACDark.rgb, _ACBody.rgb, louver), inset);
                albedo = lerp(albedo, _ACDark.rgb, Fill(v - 0.06, px));       // feet
                ao = lerp(0.75, 1.0, smoothstep(0.0, 0.25, v));
            }

            // ============================== STREET ==============================
            void ShadeStreet(Varyings i, float px, out float3 albedo, out float3 emission, out float ao)
            {
                emission = 0;
                ao = 1;
                float3 sc = i.scale;
                float2 q = float2(i.positionOS.x * sc.x, i.positionOS.z * sc.z);   // meters from pivot
                float across = _StreetAlongZ > 0.5 ? q.x : q.y;
                float along  = _StreetAlongZ > 0.5 ? q.y : q.x;
                float a = abs(across);
                float roadHalf = _RoadWidth * 0.5;
                float swEdge = roadHalf + _SidewalkWidth;

                float3 col = _GroundColor.rgb;

                // sidewalk with tile lines
                float inSidewalk = Fill(a - swEdge, px);
                float2 g = abs(frac(float2(along, a) / max(_SidewalkTile, 0.1)) - 0.5);
                float tileLine = smoothstep(0.46, 0.5, max(g.x, g.y));
                col = lerp(col, _SidewalkColor.rgb * (1.0 - 0.07 * tileLine), inSidewalk);

                // asphalt with subtle per-patch variation
                float inRoad = Fill(a - roadHalf, px);
                float patchRnd = Hash21(floor(q * 0.5));
                col = lerp(col, _AsphaltColor.rgb * (1.0 + (patchRnd - 0.5) * 0.05), inRoad);

                // curb
                float curb = Fill(a - (roadHalf + 0.18), px) * (1.0 - inRoad);
                col = lerp(col, _CurbColor.rgb, curb);

                // edge lines + dashed center line
                float halfLine = _LineWidth * 0.5;
                float edgeLine = Fill(abs(a - (roadHalf - 0.35)) - halfLine, px) * inRoad;
                float period = _DashLength + _DashGap;
                float dash = 1.0 - smoothstep(_DashLength / period - 0.01, _DashLength / period + 0.01, frac(along / period));
                float centerLine = Fill(a - halfLine, px) * dash;

                // crosswalk
                float inCw = _Crosswalk * Fill(abs(along - _CrosswalkPos) - _CrosswalkWidth * 0.5, px)
                             * Fill(a - (roadHalf - 0.45), px);
                float cwStripe = step(0.5, frac(across / 0.8));
                centerLine *= 1.0 - inCw;
                col = lerp(col, _LineColor.rgb, saturate(max(edgeLine, centerLine)));
                col = lerp(col, _LineColor.rgb, inCw * cwStripe);

                albedo = col;
            }

            // ================================ LOT ===============================
            // Signed distance to the boundary that sits 'depth' meters inside the tile edge.
            // Outer boundary is square; deeper boundaries get rounder corners.
            float LotSd(float2 p, float2 halfExt, float depth, float cornerMax, float totalDepth)
            {
                float2 h = max(halfExt - depth, 0.01);
                float r = cornerMax * saturate(depth / max(totalDepth, 0.01));
                r = max(min(r, min(h.x, h.y) - 0.005), 0.0);
                return SdRoundBox(p, h, r);
            }

            void ShadeLot(Varyings i, float px, out float3 albedo, out float3 emission, out float ao)
            {
                emission = 0;
                ao = 1;
                float3 nOS = normalize(i.normalOS);
                float3 sc = i.scale;
                float3 ms = _MeshSize.xyz;

                // plate sides and underside
                if (nOS.y < 0.5)
                {
                    float tH = saturate(((i.positionOS.y - _BottomY) * sc.y) / max(ms.y * sc.y, 0.01));
                    albedo = _PlateSideColor.rgb * lerp(0.75, 1.0, tH);
                    return;
                }

                float2 p = float2(i.positionOS.x * sc.x, i.positionOS.z * sc.z);   // meters from tile center
                float2 hx = 0.5 * float2(ms.x * sc.x, ms.z * sc.z);

                float dRoad0 = _PlateRim;
                float dRoad1 = dRoad0 + _LotRoadWidth;
                float dCurb1 = dRoad1 + _LotCurbWidth;
                float dWalk1 = dCurb1 + _LotSidewalkWidth;
                float cm = _LotCorner;

                float inRoad = Fill(LotSd(p, hx, dRoad0, cm, dWalk1), px);   // 1 once inside the rim
                float inCurb = Fill(LotSd(p, hx, dRoad1, cm, dWalk1), px);   // 1 once past the road
                float inWalk = Fill(LotSd(p, hx, dCurb1, cm, dWalk1), px);   // 1 once past the curb
                float inLot  = Fill(LotSd(p, hx, dWalk1, cm, dWalk1), px);   // 1 once past the sidewalk

                float3 col = _PlateRimColor.rgb;

                // asphalt ring with subtle patch variation
                float patchRnd = Hash21(floor(p * 0.5));
                col = lerp(col, _AsphaltColor.rgb * (1.0 + (patchRnd - 0.5) * 0.05), inRoad);

                // road markings (road only): edge lines + dashed center line
                float halfLine = _LineWidth * 0.5;
                float sdMid   = LotSd(p, hx, dRoad0 + _LotRoadWidth * 0.5, cm, dWalk1);
                float sdEdgeI = LotSd(p, hx, dRoad1 - 0.35, cm, dWalk1);
                float sdEdgeO = LotSd(p, hx, dRoad0 + 0.35, cm, dWalk1);
                float edgeLine = max(Fill(abs(sdEdgeI) - halfLine, px), Fill(abs(sdEdgeO) - halfLine, px));
                float ex = hx.x - abs(p.x);
                float ez = hx.y - abs(p.y);
                float straight = step(dWalk1 + 1.0, max(ex, ez));            // 0 in the corners
                float along = (ez < ex) ? p.x : p.y;
                float period = _DashLength + _DashGap;
                float dash = 1.0 - smoothstep(_DashLength / period - 0.01, _DashLength / period + 0.01, frac(along / period));
                float centerLine = Fill(abs(sdMid) - halfLine, px) * lerp(1.0, dash, straight) * _LotCenterLine;
                float roadOnly = inRoad * (1.0 - inCurb);
                col = lerp(col, _LineColor.rgb, saturate(max(edgeLine, centerLine)) * roadOnly);

                // curb, then tiled sidewalk
                col = lerp(col, _CurbColor.rgb, inCurb);
                float2 g = abs(frac(p / max(_SidewalkTile, 0.1)) - 0.5);
                float tileLine = smoothstep(0.46, 0.5, max(g.x, g.y));
                col = lerp(col, _SidewalkColor.rgb * (1.0 - 0.07 * tileLine), inWalk);

                // lawn with mowing stripes
                float mow = step(0.5, frac(p.x / 1.6));
                float3 lawn = _LawnColor.rgb * (1.0 + (mow - 0.5) * 0.06 + (Hash21(floor(p * 1.5)) - 0.5) * 0.04);
                col = lerp(col, lawn, inLot);

                // front path from the sidewalk to the building (+Z side)
                float footFront = _Footprint.w + 0.5 * _Footprint.y;
                float pathM = _LotPath * Fill(abs(p.x - _PathOffsetX) - _PathWidth * 0.5, px)
                              * Fill(footFront - p.y, px) * inLot;
                float3 pathCol = _PathColor.rgb * (1.0 - 0.06 * step(0.5, frac(p.y / 0.8)));
                col = lerp(col, pathCol, pathM);

                // soft contact shadow around the building footprint
                float sdF = SdRoundBox(p - _Footprint.zw, 0.5 * _Footprint.xy, 0.1);
                ao = 1.0 - 0.45 * (1.0 - smoothstep(0.0, 1.2, sdF));

                albedo = col;
            }

            // =============================== FRAGMENT ===========================
            half4 Frag(Varyings i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);

                float3 N = normalize(i.normalWS);
                float3 V = GetWorldSpaceNormalizeViewDir(i.positionWS);
                float px = max(length(fwidth(i.positionWS)), 1e-4);     // pixel size in meters (anti-aliasing)
                float night = lerp(_NightAmount, _TownNightAmount, _UseGlobalNight);

                float3 albedo, emission;
                float ao;
                #if defined(_KIND_ACUNIT)
                    ShadeAC(i, px, albedo, emission, ao);
                #elif defined(_KIND_STREET)
                    ShadeStreet(i, px, albedo, emission, ao);
                #elif defined(_KIND_LOT)
                    ShadeLot(i, px, albedo, emission, ao);
                #else
                    ShadeFacade(i, px, night, V, albedo, emission, ao);
                    // per-building variation
                    float s1 = i.seed;
                    float s2 = frac(s1 * 7.31 + 0.17);
                    albedo *= lerp(1.0, lerp(_VarTintA.rgb, _VarTintB.rgb, s1), _VarAmount);
                    albedo *= 1.0 + (s2 - 0.5) * 2.0 * _VarValue;
                #endif

                float lum = dot(albedo, float3(0.2126, 0.7152, 0.0722));
                albedo = lerp(lum.xxx, albedo, _Saturation);

                // ---- stylized main light ----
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
                    ao *= aoF.indirectAmbientOcclusion;
                #endif
                lighting *= lerp(1.0.xxx, lerp(_AOColor.rgb, 1.0.xxx, ao), _AOStrength);
                lighting *= lerp(1.0.xxx, _NightTint.rgb, night);

                float3 color = albedo * lighting;
                color += albedo * _TopLightColor.rgb * saturate(N.y) * _TopLightIntensity * (0.4 + 0.6 * lit);
                float rim = pow(1.0 - saturate(dot(N, V)), _RimPower) * saturate(NdotL + 0.5);
                color += _RimColor.rgb * rim * _RimIntensity;
                color += emission;

                color = MixFog(color, i.fogFactor);
                return half4(color, 1.0);
            }
            ENDHLSL
        }

        // ------------------------------------------------------------------
        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex ShadowVert
            #pragma fragment ShadowFrag
            #pragma multi_compile_instancing
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            struct Varyings { float4 positionCS : SV_POSITION; };

            Varyings ShadowVert(Attributes v)
            {
                Varyings o;
                UNITY_SETUP_INSTANCE_ID(v);
                float3 positionWS = TransformObjectToWorld(v.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(v.normalOS);
                #if _CASTING_PUNCTUAL_LIGHT_SHADOW
                    float3 lightDirWS = normalize(_LightPosition - positionWS);
                #else
                    float3 lightDirWS = _LightDirection;
                #endif
                float4 positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDirWS));
                #if UNITY_REVERSED_Z
                    positionCS.z = min(positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #else
                    positionCS.z = max(positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #endif
                o.positionCS = positionCS;
                return o;
            }
            half4 ShadowFrag(Varyings i) : SV_Target { return 0; }
            ENDHLSL
        }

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