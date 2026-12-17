Shader "Custom/ToonHouse"
{
    Properties
    {
        [Header(House Colors)]
        _WallColor ("Wall Color", Color) = (0.98, 0.86, 0.72, 1)
        _RoofColor ("Roof Color", Color) = (0.95, 0.45, 0.40, 1)
        _RoofEdgeColor ("Roof Gradient Color", Color) = (1.0, 0.66, 0.22, 1)
        _RoofGradient ("Roof Gradient Amount", Range(0, 1)) = 0.8
        _BaseColor ("Base Plate Color", Color) = (0.62, 0.72, 0.80, 1)
        _ChimneyColor ("Chimney Color", Color) = (0.90, 0.40, 0.32, 1)

        [Header(Structure)]
        [IntRange] _Floors ("Floors", Range(1, 2)) = 1

        [Header(Windows)]
        [IntRange] _WindowCount ("Windows Per Wall, Per Floor", Range(0, 5)) = 2
        _WindowColor ("Glass Color", Color) = (0.65, 0.78, 0.88, 1)
        _FrameColor ("Window Frame / Trim Color", Color) = (0.96, 0.66, 0.36, 1)

        [Header(Door)]
        _DoorColor ("Door Color", Color) = (0.65, 0.82, 0.75, 1)

        [Header(Soft Toon Shading)]
        _LightDir ("Light Direction (world, points toward light)", Vector) = (0.45, 0.7, -0.55, 0)
        _ShadowColor ("Shadow Tint", Color) = (0.62, 0.64, 0.88, 1)
        _ShadowThreshold ("Shadow Threshold", Range(0, 1)) = 0.45
        _ShadowSoftness ("Shadow Softness", Range(0.001, 0.5)) = 0.25
        _Gloss ("Gloss", Range(0, 1)) = 0.3

        [Header(Day Night)]
        _NightAmount ("Night Amount (local)", Range(0, 1)) = 0
        [Toggle] _UseGlobalNight ("Use Global _TownNightAmount", Float) = 1
        _NightTint ("Night Tint", Color) = (0.72, 0.78, 1.0, 1)
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }

        Pass
        {
            Cull Back
            ZWrite On

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.5
            #include "UnityCG.cginc"

            float _TownNightAmount;
            float4 _WallColor;
            float4 _RoofColor;
            float4 _RoofEdgeColor;
            float  _RoofGradient;
            float4 _BaseColor;
            float4 _ChimneyColor;
            float  _Floors;
            float  _WindowCount;
            float4 _WindowColor;
            float4 _FrameColor;
            float4 _DoorColor;
            float4 _LightDir;
            float4 _ShadowColor;
            float  _ShadowThreshold;
            float  _ShadowSoftness;
            float  _Gloss;
            float _NightAmount, _UseGlobalNight;
            float4 _NightTint;

            // ---- House dimensions (object space, cube spans -0.5 .. 0.5) ----
            static const float BASE_TOP = -0.42;   // top of the base plate
            static const float HX = 0.32;          // wall half width  (X)
            static const float HZ = 0.34;          // wall half depth  (Z)
            static const float THICK = 0.05;       // roof slab thickness
            static const float OV_X = 0.09;        // roof overhang sideways
            static const float OV_Z = 0.08;        // roof overhang front/back
            static const float SIN_T = 0.587785;   // roof slope 36 degrees
            static const float COS_T = 0.809017;
            static const float TAN_T = 0.726543;
            static const float CHIM_X = -0.17;
            static const float CHIM_Z = 0.12;

            struct appdata
            {
                float4 vertex : POSITION;
            };

            struct v2f
            {
                float4 pos    : SV_POSITION;
                float3 objPos : TEXCOORD0;
            };

            struct FragOut
            {
                float4 color : SV_Target;
                float  depth : SV_Depth;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.objPos = v.vertex.xyz;
                return o;
            }

            // ---------------- Signed distance helpers ----------------
            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            float smin(float a, float b, float k)
            {
                float h = max(k - abs(a - b), 0.0) / k;
                return min(a, b) - h * h * k * 0.25;
            }

            // Returns (distance, material id): 0 base, 1 walls, 2 roof, 3 chimney
            float2 Map(float3 p, float wallH)
            {
                float eaveY = BASE_TOP + wallH;
                float gH = HX * TAN_T;
                float apexY = eaveY + gH;

                // Base plate
                float dBase = sdRoundBox(p - float3(0, -0.46, 0), float3(0.49, 0.04, 0.49), 0.02);

                // Walls (box body)
                float bodyH = wallH * 0.5;
                float dBody = sdRoundBox(p - float3(0, BASE_TOP + bodyH, 0), float3(HX, bodyH, HZ), 0.012);

                // Gable triangle on top of the walls
                float yLow = eaveY - 0.05;
                float2 q = p.xy - float2(0.0, apexY);
                float dPlaneR = dot(q, float2( SIN_T, COS_T));
                float dPlaneL = dot(q, float2(-SIN_T, COS_T));
                float dGableBox = sdRoundBox(p - float3(0, (yLow + apexY) * 0.5, 0),
                                             float3(HX, (apexY - yLow) * 0.5, HZ), 0.012);
                float dGable = max(dGableBox, max(dPlaneR, dPlaneL));
                float dWall = min(dBody, dGable);

                // Roof: two thick rounded slabs resting on the gable lines
                float zHalf = HZ + OV_Z;
                float Ls = (HX + OV_X) / COS_T;
                float sMin = -THICK * TAN_T;
                float sMid = (Ls + sMin) * 0.5;
                float sHalf = (Ls - sMin) * 0.5;

                float2 a = p.xy - float2(0.0, apexY);
                float sR = dot(a, float2(COS_T, -SIN_T));
                float nR = dot(a, float2(SIN_T,  COS_T));
                float dRoofR = sdRoundBox(float3(sR - sMid, nR - THICK * 0.5, p.z),
                                          float3(sHalf, THICK * 0.5, zHalf), 0.022);

                float2 aL = float2(-a.x, a.y);
                float sL = dot(aL, float2(COS_T, -SIN_T));
                float nL = dot(aL, float2(SIN_T,  COS_T));
                float dRoofL = sdRoundBox(float3(sL - sMid, nL - THICK * 0.5, p.z),
                                          float3(sHalf, THICK * 0.5, zHalf), 0.022);

                float dRoof = smin(dRoofR, dRoofL, 0.03);

                // Chimney on the left slope
                float yTop = apexY + THICK / COS_T - abs(CHIM_X) * TAN_T;
                float dChim = sdRoundBox(p - float3(CHIM_X, yTop + 0.02, CHIM_Z),
                                         float3(0.04, 0.10, 0.04), 0.008);

                float d = dBase;
                float id = 0.0;
                if (dWall < d) { d = dWall; id = 1.0; }
                if (dRoof < d) { d = dRoof; id = 2.0; }
                if (dChim < d) { d = dChim; id = 3.0; }
                return float2(d, id);
            }

            float3 CalcNormal(float3 p, float wallH)
            {
                float2 e = float2(1.0, -1.0) * 0.0008;
                return normalize(
                    e.xyy * Map(p + e.xyy, wallH).x +
                    e.yyx * Map(p + e.yyx, wallH).x +
                    e.yxy * Map(p + e.yxy, wallH).x +
                    e.xxx * Map(p + e.xxx, wallH).x);
            }

            float CalcAO(float3 p, float3 n, float wallH)
            {
                float occ = 0.0;
                float sca = 1.0;
                [unroll]
                for (int i = 0; i < 4; i++)
                {
                    float h = 0.01 + 0.04 * i;
                    float d = Map(p + n * h, wallH).x;
                    occ += (h - d) * sca;
                    sca *= 0.8;
                }
                return saturate(1.0 - 4.0 * occ);
            }

            float SoftShadow(float3 ro, float3 rd, float wallH)
            {
                float res = 1.0;
                float t = 0.015;
                [loop]
                for (int i = 0; i < 32; i++)
                {
                    float h = Map(ro + rd * t, wallH).x;
                    res = min(res, 10.0 * h / t);
                    t += clamp(h, 0.01, 0.08);
                    if (res < 0.001 || t > 0.9) break;
                }
                res = saturate(res);
                return res * res * (3.0 - 2.0 * res);
            }

            // Square 4-pane window centered at lp = (0,0), half size hs
            void ApplyWindow(inout float3 col, float2 lp, float hs)
            {
                float m = max(abs(lp.x), abs(lp.y)) - hs;
                if (m < 0.0)
                {
                    bool frame = m > -0.012;
                    bool bar = abs(lp.x) < 0.006 || abs(lp.y) < 0.006;
                    float3 g = _WindowColor.rgb;
                    // glossy streak on the glass
                    if (abs((lp.x - lp.y) - hs * 0.45) < 0.008)
                        g = lerp(g, float3(1, 1, 1), 0.5);
                    col = (frame || bar) ? _FrameColor.rgb : g;
                }
            }

            FragOut frag(v2f i)
            {
                // Ray starts on the cube surface and travels away from the camera
                float3 ro = i.objPos;
                float3 camObj = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                float3 rd = normalize(ro - camObj);

                if (unity_OrthoParams.w > 0.5)
                {
                    float3 fwdWorld = -UNITY_MATRIX_V[2].xyz;
                    rd = normalize(mul((float3x3)unity_WorldToObject, fwdWorld));
                }

                float floors = (_Floors > 1.5) ? 2.0 : 1.0;
                float wallH  = (floors > 1.5) ? 0.62 : 0.34;
                float floorH = wallH / floors;
                float eaveY  = BASE_TOP + wallH;
                float gH     = HX * TAN_T;
                float apexY  = eaveY + gH;

                // Sphere tracing inside the cube
                float t = 0.0;
                float2 h = float2(1.0, 0.0);
                bool hit = false;
                [loop]
                for (int k = 0; k < 100; k++)
                {
                    float3 pp = ro + rd * t;
                    if (any(abs(pp) > 0.505)) break;
                    h = Map(pp, wallH);
                    if (h.x < 0.0007) { hit = true; break; }
                    t += h.x;
                }
                if (!hit) discard;

                float3 p = ro + rd * t;
                float id = h.y;
                float3 n = CalcNormal(p, wallH);

                float3 nW = UnityObjectToWorldNormal(n);
                float3 L = normalize(_LightDir.xyz);
                float3 V = normalize(UnityObjectToWorldDir(-rd));

                float3 col;

                if (id < 0.5)
                {
                    col = _BaseColor.rgb;
                }
                else if (id < 1.5)
                {
                    col = _WallColor.rgb;

                    bool isFrontBack = abs(n.z) > 0.7;
                    bool isSide = abs(n.x) > 0.7;

                    if (isFrontBack || isSide)
                    {
                        float u = isFrontBack ? p.x : p.z;
                        float y = p.y;

                        float doorHalfW = 0.07;
                        float doorH = floorH * 0.8;
                        bool doorWall = n.z < -0.7;   // door is on the -Z face

                        // Trim between floors
                        if (floors > 1.5 && abs(y - (BASE_TOP + floorH)) < 0.01)
                            col = lerp(col, _FrameColor.rgb, 0.7);

                        // Regular windows
                        float N = floor(_WindowCount + 0.5);
                        if (N > 0.5)
                        {
                            float faceHalf = isFrontBack ? HX : HZ;
                            float cellW = (faceHalf * 2.0) / N;
                            float cell = clamp(floor((u + faceHalf) / cellW), 0.0, N - 1.0);
                            float cx = -faceHalf + cellW * (cell + 0.5);

                            float row = clamp(floor((y - BASE_TOP) / floorH), 0.0, floors - 1.0);
                            float cy = BASE_TOP + floorH * (row + 0.55);

                            float hs = min(min(cellW * 0.3, floorH * 0.2), 0.07);

                            bool blocked = doorWall && row < 0.5 && (abs(cx) - hs < doorHalfW + 0.02);
                            if (!blocked)
                                ApplyWindow(col, float2(u - cx, y - cy), hs);
                        }

                        // Attic window in the gable triangle
                        if (isFrontBack)
                            ApplyWindow(col, float2(p.x, y - (eaveY + gH * 0.42)), 0.055);

                        // Door
                        if (doorWall)
                        {
                            float2 dp = float2(u, y - BASE_TOP);
                            if (abs(dp.x) < doorHalfW && dp.y < doorH)
                            {
                                float edge = min(doorHalfW - abs(dp.x), doorH - dp.y);
                                col = (edge < 0.012) ? _DoorColor.rgb * 0.75 : _DoorColor.rgb;

                                // knob
                                if (length(dp - float2(doorHalfW * 0.55, doorH * 0.45)) < 0.012)
                                    col = float3(1.0, 0.82, 0.30);
                            }
                        }
                    }
                }
                else if (id < 2.5)
                {
                    col = _RoofColor.rgb;
                    if (n.y < -0.5)
                    {
                        col *= 0.65; // underside of the eaves
                    }
                    else
                    {
                        float rim = pow(1.0 - saturate(dot(nW, V)), 2.0);
                        float g = pow(saturate((apexY + 0.05 - p.y) / (gH + 0.06)), 1.5);
                        g = saturate(g + rim * 0.5) * _RoofGradient;
                        col = lerp(col, _RoofEdgeColor.rgb, g);
                    }
                }
                else
                {
                    col = _ChimneyColor.rgb;
                    // dark opening on top
                    if (n.y > 0.7 && abs(p.x - CHIM_X) < 0.026 && abs(p.z - CHIM_Z) < 0.026)
                        col *= 0.35;
                }

                // Soft toon lighting
                float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                float shadow = SoftShadow(p + n * 0.004, Lo, wallH);
                float ao = CalcAO(p, n, wallH);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.6, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + V))), 48.0) * _Gloss * lit;
                col += spec * ((id > 0.5 && id < 1.5) ? 0.3 : 1.0);

                float night = lerp(_NightAmount, _TownNightAmount, _UseGlobalNight);
                col *= lerp(float3(1.0, 1.0, 1.0), _NightTint.rgb, night);

                // Write depth of the real hit point
                float4 clip = mul(UNITY_MATRIX_VP, mul(unity_ObjectToWorld, float4(p, 1.0)));
                float z = clip.z / clip.w;
                z = (UNITY_NEAR_CLIP_VALUE < 0.0) ? (z * 0.5 + 0.5) : z;

                FragOut o;
                o.color = float4(col, 1.0);
                o.depth = z;
                return o;
            }
            ENDCG
        }
    }

    Fallback Off
}