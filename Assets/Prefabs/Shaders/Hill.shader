// Toon Hills - raymarched diorama block (companion to the factory shaders).
// Built-in RP and URP. Put on a standard Unity Cube (scale 1,1,1).
// FRONT = -Z face. The cube becomes a chunk of countryside:
//   * rolling hills with toon-banded grass, a winding dirt path, a sandy-edged pond with ripples
//   * soil cross-section on the four sides (grass fringe, layered soil, pebbles)
//   * trees (round + pine), bushes and rocks scattered by a hashed grid, flowers on the grass
//   * a small cottage with a smoking chimney on the tallest hill, where the path leads
//   * drifting clouds that cast soft shadows on the hills
// Cost note: this is a heightfield + hashed-grid raymarcher. Turn off "Cast soft shadows" and/or
// "Trees" first if it is heavy on your target hardware.
Shader "Custom/ToonHills"
{
    Properties
    {
        [Header(Terrain Colors)]
        _GrassLow   ("Grass (low)",    Color) = (0.30, 0.58, 0.22, 1)
        _GrassHigh  ("Grass (high)",   Color) = (0.62, 0.80, 0.30, 1)
        _RockColor  ("Rock / steep",   Color) = (0.58, 0.54, 0.54, 1)
        _PathColor  ("Dirt path",      Color) = (0.82, 0.66, 0.42, 1)
        _SandColor  ("Pond sand",      Color) = (0.90, 0.82, 0.58, 1)
        _SoilColor  ("Soil (sides)",   Color) = (0.56, 0.38, 0.24, 1)
        _SoilDark   ("Deep soil",      Color) = (0.34, 0.24, 0.20, 1)

        [Header(Flora)]
        _LeafColor  ("Leaves",         Color) = (0.38, 0.72, 0.26, 1)
        _LeafAlt    ("Leaves (variation)", Color) = (0.68, 0.76, 0.22, 1)
        _PineColor  ("Pine",           Color) = (0.17, 0.46, 0.30, 1)
        _TrunkColor ("Trunk",          Color) = (0.55, 0.36, 0.22, 1)

        [Header(Water and Sky)]
        _WaterShallow ("Water (shallow)", Color) = (0.45, 0.82, 0.90, 1)
        _WaterDeep    ("Water (deep)",    Color) = (0.15, 0.45, 0.78, 1)
        _SkyTop       ("Sky top",         Color) = (0.38, 0.65, 0.95, 1)
        _SkyHorizon   ("Sky horizon",     Color) = (0.82, 0.92, 1.00, 1)

        [Header(Cottage)]
        _WallColor  ("Wall",           Color) = (0.97, 0.92, 0.80, 1)
        _RoofColor  ("Roof",           Color) = (0.78, 0.30, 0.22, 1)
        _DoorColor  ("Door",           Color) = (0.50, 0.30, 0.18, 1)
        _FrameColor ("Window frame",   Color) = (0.98, 0.96, 0.90, 1)
        _GlassColor ("Window glass",   Color) = (0.40, 0.70, 0.92, 1)

        [Header(Shape)]
        _HillHeight ("Hill height", Range(0.6, 1.4)) = 1.0
        _Bands      ("Grass toon bands (0 = smooth)", Range(0, 10)) = 6

        [Header(Details)]
        [Toggle] _Trees   ("Trees, bushes, rocks", Float) = 1
        [Toggle] _Cottage ("Cottage", Float) = 1
        [Toggle] _Clouds  ("Clouds", Float) = 1
        [Toggle] _Flowers ("Flowers", Float) = 1
        [Toggle] _Sky     ("Paint sky behind the hills (opaque cube)", Float) = 0

        [Header(Animation)]
        [Toggle] _Animate ("Animate (clouds, smoke, water)", Float) = 1
        _AnimSpeed ("Animation speed", Range(0, 3)) = 1

        [Header(Soft Toon Shading)]
        _LightYaw   ("Light yaw (degrees)",   Range(0, 360)) = 127
        _LightPitch ("Light pitch (degrees)", Range(5, 90))  = 58
        _ShadowColor ("Shadow tint", Color) = (0.55, 0.60, 0.85, 1)
        _ShadowThreshold ("Shadow threshold", Range(0, 1)) = 0.45
        _ShadowSoftness ("Shadow softness", Range(0.001, 0.5)) = 0.25
        _Gloss ("Gloss", Range(0, 1)) = 0.2
        [Toggle] _SoftShadows ("Cast soft shadows (slower)", Float) = 1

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
            float4 _GrassLow, _GrassHigh, _RockColor, _PathColor, _SandColor, _SoilColor, _SoilDark;
            float4 _LeafColor, _LeafAlt, _PineColor, _TrunkColor;
            float4 _WaterShallow, _WaterDeep, _SkyTop, _SkyHorizon;
            float4 _WallColor, _RoofColor, _DoorColor, _FrameColor, _GlassColor;
            float  _HillHeight, _Bands;
            float  _Trees, _Cottage, _Clouds, _Flowers, _Sky;
            float  _Animate, _AnimSpeed;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;
            float _NightAmount, _UseGlobalNight;
            float4 _NightTint;

            static const float WATER_Y = -0.355;        // pond surface height
            static const float TREE_YMAX = 0.28;        // nothing but clouds above this height
            static const float2 POND_C = float2(0.05, -0.26);
            static const float2 COT = float2(-0.15, 0.15);   // cottage position (top of the big hill)
            static const float CELL = 0.11;             // tree grid cell size

            struct appdata { float4 vertex : POSITION; };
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

            // ---------------- helpers ----------------
            float hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float smin(float a, float b, float k)
            {
                float h = max(k - abs(a - b), 0.0) / k;
                return min(a, b) - h * h * k * 0.25;
            }

            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            float sdCylY(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.xz) - r, abs(p.y) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdEllipsoid(float3 p, float3 r)
            {
                return (length(p / r) - 1.0) * min(r.x, min(r.y, r.z));
            }

            // Cone with its base (radius r) on y = 0 and apex at y = h
            float sdCone(float3 p, float r, float h)
            {
                float q = length(p.xz);
                float dd = (q * h + p.y * r - r * h) / sqrt(h * h + r * r);
                return max(dd, -p.y);
            }

            float G(float2 q, float2 c, float s)
            {
                float2 d = q - c;
                return exp(-dot(d, d) / (s * s));
            }

            // ---------------- terrain ----------------
            float PathCenter(float z)
            {
                float amp = 0.18 * saturate((0.12 - z) * 2.5);
                return COT.x + amp * sin((z - 0.11) * 5.0);
            }

            // 1 on the dirt path (winding from the cottage door to the front edge), 0 elsewhere
            float PathMask(float2 q)
            {
                float c = PathCenter(q.y);
                float w = lerp(0.020, 0.032, saturate((0.11 - q.y) * 2.0));
                float m = 1.0 - smoothstep(w, w + 0.016, abs(q.x - c));
                return m * smoothstep(0.125, 0.105, q.y);
            }

            float HillsBase(float2 q)
            {
                float k = _HillHeight;
                float h = -0.30;
                h += k * 0.30 * G(q, float2(-0.15, 0.15), 0.30);
                h += k * 0.19 * G(q, float2(0.32, -0.05), 0.24);
                h += k * 0.12 * G(q, float2(-0.32, -0.30), 0.20);
                h += k * 0.10 * G(q, float2(0.10, 0.36), 0.20);
                h += k * 0.07 * G(q, float2(0.38, 0.30), 0.14);
                h -= 0.13 * G(q, POND_C, 0.14);                       // pond basin
                h += k * 0.006 * sin(q.x * 11.0 + 1.3) * sin(q.y * 9.0 + 0.4);
                return h;
            }

            float Hills(float2 q)
            {
                return HillsBase(q) - 0.005 * PathMask(q);
            }

            // Material ids: 0 terrain, 1 water, 2 trunk, 3 round tree leaves, 4 pine, 5 bush, 6 rock / chimney,
            //   7 cottage wall, 8 cottage roof, 9 cloud / smoke
            float2 Map(float3 p)
            {
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;

                // terrain block (heightfield, 0.6 = Lipschitz safety factor)
                float hT = Hills(p.xz);
                float box = max(abs(p.x) - 0.46, abs(p.z) - 0.46);
                float d = max(max((p.y - hT) * 0.6, box), -(p.y + 0.47));
                float id = 0.0;

                // pond water slab
                float dW = max(max(p.y - WATER_Y, -(p.y - (WATER_Y - 0.06))), length(p.xz - POND_C) - 0.15);
                if (dW < d) { d = dW; id = 1.0; }

                // ---------------- trees, bushes, rocks on a hashed grid ----------------
                if (_Trees > 0.5 && p.y < TREE_YMAX)
                {
                    float2 cid = floor((p.xz + 0.5) / CELL);
                    float2 cc = (cid + 0.5) * CELL - 0.5;
                    float hs = hash21(cid);
                    if (hs < 0.55 && all(abs(cc) < 0.40))
                    {
                        float hs2 = hash21(cid + 17.0);
                        float hs3 = hash21(cid + 41.0);
                        float2 tc = cc + (float2(hs2, hs3) - 0.5) * 0.016;
                        float hb = HillsBase(tc);
                        bool valid = (PathMask(tc) < 0.15) && (hb > WATER_Y + 0.035) && (length(tc - COT) > 0.10);
                        if (valid)
                        {
                            // never step out of this cell so neighbouring trees are not skipped
                            float bd = 0.055 - max(abs(p.x - cc.x), abs(p.z - cc.y));
                            d = min(d, max(bd, 0.006));

                            float sc = 0.8 + 0.35 * hs3;
                            float3 u = (p - float3(tc.x, hb - 0.008, tc.y)) / sc;
                            float dObj;
                            float oid;

                            if (hs < 0.08)
                            {
                                dObj = sdEllipsoid(u - float3(0, 0.008, 0), float3(0.028, 0.018, 0.024));
                                dObj += 0.002 * sin(u.x * 140.0) * sin(u.z * 140.0);
                                oid = 6.0;
                            }
                            else if (hs < 0.30)
                            {
                                float dTr = sdCylY(u - float3(0, 0.025, 0), 0.007, 0.025);
                                float dCr = smin(length(u - float3(0, 0.07, 0)) - 0.034,
                                                 length(u - float3(0.015, 0.098, 0.005)) - 0.025, 0.02);
                                dCr = smin(dCr, length(u - float3(-0.016, 0.086, -0.01)) - 0.024, 0.02);
                                if (dTr < dCr) { dObj = dTr; oid = 2.0; } else { dObj = dCr; oid = 3.0; }
                            }
                            else if (hs < 0.45)
                            {
                                float dTr = sdCylY(u - float3(0, 0.012, 0), 0.006, 0.012);
                                float c1 = sdCone(u - float3(0, 0.018, 0), 0.038, 0.055);
                                float c2 = sdCone(u - float3(0, 0.048, 0), 0.030, 0.048);
                                float c3 = sdCone(u - float3(0, 0.078, 0), 0.021, 0.040);
                                float dPn = min(c1, min(c2, c3));
                                if (dTr < dPn) { dObj = dTr; oid = 2.0; } else { dObj = dPn; oid = 4.0; }
                            }
                            else
                            {
                                dObj = sdEllipsoid(u - float3(0, 0.014, 0), float3(0.026, 0.020, 0.026));
                                dObj += 0.0015 * sin(u.x * 120.0) * sin(u.y * 120.0);
                                oid = 5.0;
                            }
                            dObj *= sc;
                            if (dObj < d) { d = dObj; id = oid; }
                        }
                    }
                }

                // ---------------- cottage with smoking chimney ----------------
                if (_Cottage > 0.5)
                {
                    float dCyl = length(p.xz - COT) - 0.09;
                    if (dCyl < 0.02)
                    {
                        float hb = HillsBase(COT) - 0.01;
                        float3 u = p - float3(COT.x, hb, COT.y);

                        float dWa = sdRoundBox(u - float3(0, 0.03, 0), float3(0.045, 0.03, 0.04), 0.003);
                        if (dWa < d) { d = dWa; id = 7.0; }

                        float3 rq = u - float3(0, 0.06, 0);
                        float2 rn = normalize(float2(0.035, 0.053));
                        float dPl = dot(float2(abs(rq.x), rq.y) - float2(0.0, 0.035), rn);
                        float dRf = max(max(dPl, -rq.y), abs(rq.z) - 0.048);
                        if (dRf < d) { d = dRf; id = 8.0; }

                        float dCh = sdRoundBox(u - float3(0.025, 0.085, 0.012), float3(0.008, 0.02, 0.008), 0.002);
                        if (dCh < d) { d = dCh; id = 6.0; }

                        for (int j = 0; j < 2; j++)
                        {
                            float f = frac(tm * 0.25 + j * 0.5);
                            float3 sp = float3(0.025 + 0.012 * sin(f * 6.2831), 0.108 + f * 0.12, 0.012);
                            float dSm = length(u - sp) - (0.007 + 0.014 * sin(f * 3.14159));
                            if (dSm < d) { d = dSm; id = 9.0; }
                        }
                    }
                    else
                    {
                        d = min(d, dCyl);
                    }
                }

                // ---------------- drifting clouds ----------------
                if (_Clouds > 0.5)
                {
                    if (p.y > 0.30)
                    {
                        float dC = 1000.0;
                        for (int c = 0; c < 3; c++)
                        {
                            float cx = lerp(-0.62, 0.62, frac(tm * 0.012 + c * 0.37));
                            float cz = (c == 0) ? -0.22 : ((c == 1) ? 0.20 : 0.02);
                            float cy = (c == 0) ? 0.38 : ((c == 1) ? 0.41 : 0.44);
                            float3 cp = p - float3(cx, cy, cz);
                            cp.y *= 1.6;
                            float s1 = length(cp) - 0.05;
                            float s2 = length(cp - float3(0.05, -0.008, 0.01)) - 0.04;
                            float s3 = length(cp - float3(-0.05, -0.012, -0.005)) - 0.038;
                            float s4 = length(cp - float3(0.01, 0.02, 0.0)) - 0.035;
                            dC = min(dC, smin(smin(s1, s2, 0.03), smin(s3, s4, 0.03), 0.03));
                        }
                        dC *= 0.6;
                        if (dC < d) { d = dC; id = 9.0; }
                    }
                    else
                    {
                        d = min(d, 0.33 - p.y);
                    }
                }

                return float2(d, id);
            }

            float3 CalcNormal(float3 p)
            {
                float2 e = float2(1.0, -1.0) * 0.0008;
                return normalize(
                    e.xyy * Map(p + e.xyy).x +
                    e.yyx * Map(p + e.yyx).x +
                    e.yxy * Map(p + e.yxy).x +
                    e.xxx * Map(p + e.xxx).x);
            }

            float CalcAO(float3 p, float3 n)
            {
                float occ = 0.0;
                float sca = 1.0;
                [unroll]
                for (int i = 0; i < 4; i++)
                {
                    float h = 0.01 + 0.04 * i;
                    float d = Map(p + n * h).x;
                    occ += (h - d) * sca;
                    sca *= 0.8;
                }
                return saturate(1.0 - 4.0 * occ);
            }

            float SoftShadow(float3 ro, float3 rd)
            {
                float res = 1.0;
                float t = 0.015;
                [loop]
                for (int i = 0; i < 28; i++)
                {
                    float h = Map(ro + rd * t).x;
                    res = min(res, 10.0 * h / t);
                    t += clamp(h, 0.01, 0.08);
                    if (res < 0.001 || t > 0.9) break;
                }
                res = saturate(res);
                return res * res * (3.0 - 2.0 * res);
            }

            float3 LightDirWS()
            {
                float yaw = radians(_LightYaw);
                float pit = radians(_LightPitch);
                return float3(cos(pit) * sin(yaw), sin(pit), cos(pit) * cos(yaw));
            }

            float DepthOf(float3 pObj)
            {
                float4 clip = mul(UNITY_MATRIX_VP, mul(unity_ObjectToWorld, float4(pObj, 1.0)));
                float z = clip.z / clip.w;
                return (UNITY_NEAR_CLIP_VALUE < 0.0) ? (z * 0.5 + 0.5) : z;
            }

            // Rectangular 4-pane window centred at lp = (0,0), half size hs
            void ApplyWindow(inout float3 col, float2 lp, float2 hs)
            {
                float2 q = abs(lp) - hs;
                float m = max(q.x, q.y);
                if (m < 0.0)
                {
                    bool frame = m > -0.003;
                    bool bar = abs(lp.x) < 0.0015;
                    col = (frame || bar) ? _FrameColor.rgb : _GlassColor.rgb;
                }
            }

            FragOut frag(v2f i)
            {
                float3 ro = i.objPos;
                float3 camObj = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                float3 rd = normalize(ro - camObj);
                if (unity_OrthoParams.w > 0.5)
                {
                    float3 fwdWorld = -UNITY_MATRIX_V[2].xyz;
                    rd = normalize(mul((float3x3)unity_WorldToObject, fwdWorld));
                }

                float t = 0.0;
                float2 h = float2(1.0, 0.0);
                bool hit = false;
                [loop]
                for (int k = 0; k < 128; k++)
                {
                    float3 pp = ro + rd * t;
                    if (any(abs(pp) > 0.505)) break;
                    h = Map(pp);
                    if (h.x < 0.0007) { hit = true; break; }
                    t += h.x;
                }

                if (!hit)
                {
                    if (_Sky < 0.5) discard;
                    float3 skyCol = lerp(_SkyHorizon.rgb, _SkyTop.rgb, saturate(rd.y * 1.6 + 0.15));
                    FragOut so;
                    so.color = float4(skyCol, 1.0);
                    so.depth = DepthOf(ro);
                    return so;
                }

                float3 p = ro + rd * t;
                float id = h.y;
                float3 n = CalcNormal(p);

                float3 nW = UnityObjectToWorldNormal(n);
                float3 L = normalize(LightDirWS());
                float3 V = normalize(UnityObjectToWorldDir(-rd));

                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;
                float3 col = _GrassLow.rgb;
                float glossMul = 1.0;

                // ---------------- terrain ----------------
                if (id < 0.5)
                {
                    if (n.y > 0.55)
                    {
                        // toon-banded grass by height
                        float hb = saturate((p.y + 0.40) / 0.45);
                        float hq = hb;
                        if (_Bands > 0.5)
                        {
                            float bf = hb * _Bands;
                            hq = (floor(bf) + smoothstep(0.42, 0.58, frac(bf))) / _Bands;
                        }
                        col = lerp(_GrassLow.rgb, _GrassHigh.rgb, saturate(hq));

                        // steep slopes show rock
                        col = lerp(col, _RockColor.rgb, smoothstep(0.82, 0.68, n.y) * 0.6);

                        // sandy rim around the pond
                        float depthW = p.y - WATER_Y;
                        col = lerp(col, _SandColor.rgb, 1.0 - smoothstep(0.004, 0.016, depthW));

                        // dirt path
                        float pm = PathMask(p.xz);
                        col = lerp(col, _PathColor.rgb, smoothstep(0.35, 0.65, pm));

                        // flowers
                        if (_Flowers > 0.5 && pm < 0.1 && depthW > 0.02 && n.y > 0.8)
                        {
                            float2 g = p.xz * 30.0;
                            float2 gc = floor(g);
                            float2 gf = frac(g) - 0.5;
                            float hs = hash21(gc);
                            if (hs > 0.88 && length(gf) < 0.14)
                            {
                                float hc = hash21(gc + 3.0);
                                col = (hc < 0.33) ? float3(0.98, 0.97, 0.92) : ((hc < 0.66) ? float3(1.0, 0.85, 0.25) : float3(1.0, 0.55, 0.68));
                            }
                        }
                    }
                    else if (n.y < -0.7)
                    {
                        col = _SoilDark.rgb * 0.8;
                    }
                    else
                    {
                        // block sides: grass fringe, layered soil, pebbles
                        float dep = Hills(p.xz) - p.y;
                        if (dep < 0.02)
                        {
                            col = _GrassLow.rgb * 0.9;
                        }
                        else
                        {
                            col = _SoilColor.rgb;
                            col *= lerp(0.88, 1.0, step(0.15, frac(dep * 14.0)));
                            if (p.y < -0.40) col = lerp(col, _SoilDark.rgb, 0.7);
                            float2 sg = float2(p.x + p.z, p.y) * 35.0;
                            float hs = hash21(floor(sg));
                            if (hs > 0.9 && length(frac(sg) - 0.5) < 0.2) col *= 0.75;
                        }
                    }
                }
                // ---------------- water ----------------
                else if (id < 1.5)
                {
                    float depthW = saturate((WATER_Y - Hills(p.xz)) / 0.05);
                    col = lerp(_WaterShallow.rgb, _WaterDeep.rgb, depthW);
                    float rr = length(p.xz - POND_C);
                    float ring = step(0.93, 0.5 + 0.5 * sin(rr * 70.0 - tm * 2.0));
                    float ripple = step(0.94, 0.5 + 0.5 * sin(p.x * 55.0 + tm * 1.2) * sin(p.z * 47.0 - tm));
                    col = lerp(col, float3(0.92, 0.98, 1.0), max(ring * 0.25, ripple * 0.18));
                    if (Hills(p.xz) > WATER_Y - 0.008) col = lerp(col, float3(1, 1, 1), 0.7);   // foam at the shore
                    glossMul = 3.0;
                }
                // ---------------- trunk ----------------
                else if (id < 2.5)
                {
                    col = _TrunkColor.rgb * lerp(0.85, 1.0, step(0.3, frac(p.y * 90.0)));
                }
                // ---------------- round tree leaves / pine / bush ----------------
                else if (id < 5.5)
                {
                    float2 cid = floor((p.xz + 0.5) / CELL);
                    float tint = hash21(cid + 7.0);
                    float3 baseCol;
                    if (id < 3.5) baseCol = lerp(_LeafColor.rgb, _LeafAlt.rgb, tint);
                    else if (id < 4.5) baseCol = lerp(_PineColor.rgb, _PineColor.rgb * 1.25, tint);
                    else baseCol = lerp(_LeafColor.rgb, _LeafAlt.rgb, tint * 0.6) * 0.92;
                    col = baseCol * lerp(0.82, 1.1, saturate(n.y * 0.5 + 0.5));
                }
                // ---------------- rock / chimney ----------------
                else if (id < 6.5)
                {
                    float2 cid = floor((p.xz + 0.5) / CELL);
                    col = _RockColor.rgb * lerp(0.85, 1.1, hash21(cid + 5.0));
                }
                // ---------------- cottage wall ----------------
                else if (id < 7.5)
                {
                    float hbC = HillsBase(COT) - 0.01;
                    float3 u = p - float3(COT.x, hbC, COT.y);
                    col = _WallColor.rgb;
                    if (u.y < 0.008) col = _RockColor.rgb;
                    if (n.z < -0.7)
                    {
                        if (abs(u.x) < 0.010 && u.y < 0.036)
                            col = _DoorColor.rgb;
                        else if (abs(u.x) > 0.018)
                            ApplyWindow(col, float2(u.x - ((u.x < 0.0) ? -0.029 : 0.029), u.y - 0.04), float2(0.009, 0.009));
                    }
                    if (abs(n.x) > 0.7)
                        ApplyWindow(col, float2(u.z, u.y - 0.04), float2(0.012, 0.009));
                }
                // ---------------- cottage roof ----------------
                else if (id < 8.5)
                {
                    if (abs(n.z) > 0.7)
                    {
                        col = _WallColor.rgb;
                    }
                    else
                    {
                        col = _RoofColor.rgb;
                        if (abs(frac(p.z * 45.0) - 0.5) > 0.46) col *= 0.88;
                    }
                }
                // ---------------- cloud / smoke ----------------
                else
                {
                    col = float3(1.0, 1.0, 1.0);
                }

                // ---------------- soft toon lighting ----------------
                float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                float shadow = 1.0;
                if (_SoftShadows > 0.5)
                    shadow = SoftShadow(p + n * 0.004, Lo);
                float ao = CalcAO(p, n);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;
                if (id > 8.5) lit = lerp(0.65, 1.0, lit);

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.65, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + V))), 48.0) * _Gloss * glossMul * lit;
                float specMask = (id < 0.5 || (id > 2.5 && id < 6.5) || id > 8.5) ? 0.15 : 1.0;
                col += spec * specMask;

                FragOut o;
                float night = lerp(_NightAmount, _TownNightAmount, _UseGlobalNight);
                col *= lerp(float3(1.0, 1.0, 1.0), _NightTint.rgb, night);
                o.color = float4(col, 1.0);
                o.depth = DepthOf(p);
                return o;
            }
            ENDCG
        }
    }

    Fallback Off
}