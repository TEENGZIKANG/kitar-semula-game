// Toon Glass Recycling Factory (cutaway) - ToonHouse-style soft toon shading.
// Built-in RP and URP. Put on a standard Unity Cube (scale 1,1,1).
// FRONT = -Z face. Layout (different from the aluminium factory):
//   * tall window TOWER at the back-right with a bottle sign on the roof
//   * low WING at the front-left with a CUTAWAY showing three colour sorting bins,
//     a crusher, a rotary furnace (glowing end cap) and a conveyor
//   * sparkling PILE of green crushed glass in the left yard, sorting bins in the right yard
Shader "Custom/ToonGlassFactory"
{
    Properties
    {
        [Header(Building Colors)]
        _WallColor      ("Wing wall",        Color) = (0.94, 0.86, 0.70, 1)
        _PlinthColor    ("Plinth",           Color) = (0.72, 0.62, 0.48, 1)
        _TrimColor      ("Blue trim",        Color) = (0.28, 0.52, 0.88, 1)
        _TowerColor     ("Tower wall",       Color) = (0.97, 0.92, 0.80, 1)
        _GlassColor     ("Window glass",     Color) = (0.40, 0.65, 0.92, 1)
        _FrameColor     ("Window frame",     Color) = (0.98, 0.96, 0.90, 1)
        _RoofColor      ("Roof",             Color) = (0.82, 0.62, 0.44, 1)
        _RoofLipColor   ("Roof edge",        Color) = (0.96, 0.88, 0.72, 1)
        _SignColor      ("Sign board",       Color) = (0.22, 0.45, 0.85, 1)
        _SignLetterColor("Sign symbol",      Color) = (0.97, 0.97, 1.00, 1)

        [Header(Inside Colors)]
        _FloorColor     ("Inside floor",     Color) = (0.55, 0.50, 0.45, 1)
        _InnerWallColor ("Inside wall",      Color) = (0.82, 0.74, 0.60, 1)
        _MachineColor   ("Crusher",          Color) = (0.62, 0.66, 0.73, 1)
        _FurnaceColor   ("Furnace (glowing)", Color) = (1.00, 0.50, 0.12, 1)
        _FurnaceRingColor("Furnace rings",   Color) = (0.30, 0.30, 0.35, 1)
        _MetalColor     ("Metal / supports", Color) = (0.58, 0.62, 0.70, 1)
        _ConveyorColor  ("Conveyor belt",    Color) = (0.25, 0.26, 0.30, 1)

        [Header(Bins and Glass)]
        _BinGreen       ("Bin green",        Color) = (0.30, 0.70, 0.35, 1)
        _BinBrown       ("Bin brown",        Color) = (0.65, 0.42, 0.25, 1)
        _BinBlue        ("Bin blue/clear",   Color) = (0.40, 0.65, 0.95, 1)
        _GlassPileColor ("Glass pile",       Color) = (0.35, 0.80, 0.50, 1)
        _SmokeColor     ("Steam",            Color) = (0.97, 0.97, 1.00, 1)
        _BaseColor      ("Ground plate",     Color) = (0.86, 0.82, 0.70, 1)
        _YardColor      ("Concrete yard",    Color) = (0.74, 0.72, 0.66, 1)

        [Header(Wing Size)]
        _WingWidth  ("Wing width",  Range(0.4, 0.8))   = 0.62
        _WingDepth  ("Wing depth",  Range(0.25, 0.5))  = 0.36
        _WingHeight ("Wing height", Range(0.12, 0.3))  = 0.20

        [Header(Tower Size)]
        _TowerWidth ("Tower width", Range(0.18, 0.34)) = 0.28
        _TowerDepth ("Tower depth", Range(0.2, 0.4))   = 0.30
        [IntRange] _TowerFloors ("Tower floors", Range(2, 4)) = 3

        [Header(Cutaway)]
        [Toggle] _Cutaway ("Cutaway (front-left of wing)", Float) = 1
        _CutWidth ("Cutaway width", Range(0.15, 0.5))  = 0.34
        _CutDepth ("Cutaway depth", Range(0.15, 0.35)) = 0.24

        [Header(Details)]
        [IntRange] _WingWindows ("Wing windows", Range(0, 5)) = 3
        [IntRange] _TowerCols   ("Tower window columns", Range(1, 4)) = 3
        [Toggle] _Sign      ("Bottle sign", Float) = 1
        [Toggle] _Steam     ("Vent + steam", Float) = 1
        [Toggle] _GlassPile ("Glass pile", Float) = 1
        [IntRange] _YardBins ("Yard sorting bins", Range(0, 3)) = 3

        [Header(Animation)]
        [Toggle] _Animate ("Animate (furnace glow, conveyor, steam, sparkle)", Float) = 1
        _AnimSpeed ("Animation speed", Range(0, 3)) = 1
        [Toggle] _Sparkle ("Glass sparkle", Float) = 1

        [Header(Soft Toon Shading)]
        _LightYaw   ("Light yaw (degrees)",   Range(0, 360)) = 127
        _LightPitch ("Light pitch (degrees)", Range(5, 90))  = 58
        _ShadowColor ("Shadow tint", Color) = (0.62, 0.64, 0.88, 1)
        _ShadowThreshold ("Shadow threshold", Range(0, 1)) = 0.45
        _ShadowSoftness ("Shadow softness", Range(0.001, 0.5)) = 0.25
        _Gloss ("Gloss", Range(0, 1)) = 0.3
        [Toggle] _SoftShadows ("Cast soft shadows (slower)", Float) = 1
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

            float4 _WallColor, _PlinthColor, _TrimColor, _TowerColor, _GlassColor, _FrameColor;
            float4 _RoofColor, _RoofLipColor, _SignColor, _SignLetterColor;
            float4 _FloorColor, _InnerWallColor, _MachineColor, _FurnaceColor, _FurnaceRingColor;
            float4 _MetalColor, _ConveyorColor;
            float4 _BinGreen, _BinBrown, _BinBlue, _GlassPileColor, _SmokeColor, _BaseColor, _YardColor;
            float  _WingWidth, _WingDepth, _WingHeight;
            float  _TowerWidth, _TowerDepth, _TowerFloors;
            float  _Cutaway, _CutWidth, _CutDepth;
            float  _WingWindows, _TowerCols, _Sign, _Steam, _GlassPile, _YardBins;
            float  _Animate, _AnimSpeed, _Sparkle;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;

            static const float BASE_TOP = -0.42;   // top of the ground plate
            static const float WING_X0 = -0.44;    // left edge of the wing
            static const float WING_FZ = -0.28;    // front edge (z) of the wing
            static const float FLOOR_H = 0.115;    // tower floor height
            static const float PILE_Z = -0.39;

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

            // ---------------- Signed distance helpers ----------------
            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            float sdBox2(float2 p, float2 b)
            {
                float2 q = abs(p) - b;
                return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
            }

            float sdCylY(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.xz) - r, abs(p.y) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdCylZ(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.xy) - r, abs(p.z) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdEllipsoid(float3 p, float3 r)
            {
                return (length(p / r) - 1.0) * min(r.x, min(r.y, r.z));
            }

            bool Is(float a, float b)
            {
                return abs(a - b) < 0.5;
            }

            // Material ids: 0 ground, 1 wing wall, 2 tower wall, 3 roof, 4 sign board,
            //   5 crusher, 6 furnace, 7 inside bin, 8 metal, 9 conveyor, 10 glass pile,
            //   11 yard bin, 12 vent pipe, 13 steam
            float2 Map(float3 p)
            {
                float ww = _WingWidth;
                float wd = _WingDepth;
                float wh = _WingHeight;
                float wcx = WING_X0 + ww * 0.5;
                float wcz = WING_FZ + wd * 0.5;
                float eaveW = BASE_TOP + wh;
                float floorY = BASE_TOP + 0.03;
                float cw = min(_CutWidth, ww - 0.12);
                float cd = min(_CutDepth, wd - 0.10);
                bool cutOn = _Cutaway > 0.5;

                float floors = floor(_TowerFloors + 0.5);
                float tw = _TowerWidth;
                float td = _TowerDepth;
                float th = floors * FLOOR_H + 0.05;
                float tcx = 0.43 - tw * 0.5;
                float tcz = 0.43 - td * 0.5;
                float towerTop = BASE_TOP + th;

                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;

                // ground plate
                float d = sdRoundBox(p - float3(0, -0.46, 0), float3(0.49, 0.04, 0.49), 0.02);
                float id = 0.0;

                // cutaway box (front-left corner of the wing)
                float cx0 = WING_X0 - 0.02;
                float cx1 = WING_X0 + cw;
                float cz0 = WING_FZ - 0.02;
                float cz1 = WING_FZ + cd;
                float cy0 = floorY;
                float cy1 = 1.0;
                float3 cutC = float3((cx0 + cx1) * 0.5, (cy0 + cy1) * 0.5, (cz0 + cz1) * 0.5);
                float3 cutH = float3((cx1 - cx0) * 0.5, (cy1 - cy0) * 0.5, (cz1 - cz0) * 0.5);
                float dCut = sdRoundBox(p - cutC, cutH, 0.0);

                // ---------------- wing ----------------
                float dWing = sdRoundBox(p - float3(wcx, BASE_TOP + wh * 0.5, wcz), float3(ww * 0.5, wh * 0.5, wd * 0.5), 0.012);
                if (cutOn) dWing = max(dWing, -dCut);
                if (dWing < d) { d = dWing; id = 1.0; }

                // wing roof slab + low lip
                {
                    float ox = ww * 0.5 + 0.02;
                    float oz = wd * 0.5 + 0.02;
                    float slab  = sdRoundBox(p - float3(wcx, eaveW + 0.012, wcz), float3(ox, 0.012, oz), 0.008);
                    float outer = sdRoundBox(p - float3(wcx, eaveW + 0.026, wcz), float3(ox, 0.026, oz), 0.008);
                    float inner = sdRoundBox(p - float3(wcx, eaveW + 0.036, wcz), float3(ox - 0.016, 0.036, oz - 0.016), 0.004);
                    float dRoofW = min(slab, max(outer, -inner));
                    if (cutOn) dRoofW = max(dRoofW, -dCut);
                    if (dRoofW < d) { d = dRoofW; id = 3.0; }
                }

                // ---------------- tower ----------------
                float dTower = sdRoundBox(p - float3(tcx, BASE_TOP + th * 0.5, tcz), float3(tw * 0.5, th * 0.5, td * 0.5), 0.012);
                if (dTower < d) { d = dTower; id = 2.0; }

                // tower roof slab + small roof house
                {
                    float slabT = sdRoundBox(p - float3(tcx, towerTop + 0.014, tcz), float3(tw * 0.5 + 0.02, 0.014, td * 0.5 + 0.02), 0.008);
                    float house = sdRoundBox(p - float3(tcx - tw * 0.18, towerTop + 0.05, tcz + td * 0.15), float3(0.05, 0.036, 0.045), 0.008);
                    float dRT = min(slabT, house);
                    if (dRT < d) { d = dRT; id = 3.0; }
                }

                // bottle sign board on the tower roof (front)
                if (_Sign > 0.5)
                {
                    float signCy = towerTop + 0.10;
                    float signZ = tcz - td * 0.5 + 0.04;
                    float board = sdRoundBox(p - float3(tcx, signCy, signZ), float3(tw * 0.5 - 0.01, 0.055, 0.008), 0.005);
                    float legs = min(
                        sdRoundBox(p - float3(tcx - tw * 0.3, towerTop + 0.03, signZ), float3(0.008, 0.025, 0.008), 0.003),
                        sdRoundBox(p - float3(tcx + tw * 0.3, towerTop + 0.03, signZ), float3(0.008, 0.025, 0.008), 0.003));
                    if (board < d) { d = board; id = 4.0; }
                    if (legs < d) { d = legs; id = 8.0; }
                }

                // ---------------- inside the cutaway ----------------
                // three sorting bins along the back wall
                for (int b = 0; b < 3; b++)
                {
                    float bx = WING_X0 + cw * (0.17 + 0.33 * b);
                    float bz = WING_FZ + cd * 0.80;
                    float dB = sdRoundBox(p - float3(bx, floorY + 0.045, bz), float3(0.036, 0.045, 0.032), 0.006);
                    if (dB < d) { d = dB; id = 7.0; }
                }

                // crusher with hopper (left, front)
                {
                    float kx = WING_X0 + cw * 0.25;
                    float kz = WING_FZ + cd * 0.42;
                    float dBody = sdRoundBox(p - float3(kx, floorY + 0.045, kz), float3(0.05, 0.045, 0.045), 0.008);
                    float dHop  = sdRoundBox(p - float3(kx, floorY + 0.11, kz), float3(0.04, 0.022, 0.04), 0.008);
                    float dK = min(dBody, dHop);
                    if (dK < d) { d = dK; id = 5.0; }
                }

                // rotary furnace (axis along Z, so the glowing end cap faces the camera)
                float rfx = WING_X0 + cw * 0.80;
                float rfz = WING_FZ + cd * 0.40;
                {
                    float dFu = sdCylZ(p - float3(rfx, floorY + 0.07, rfz), 0.055, 0.05);
                    float dBase = sdRoundBox(p - float3(rfx, floorY + 0.012, rfz), float3(0.06, 0.012, 0.06), 0.004);
                    if (dFu < d) { d = dFu; id = 6.0; }
                    if (dBase < d) { d = dBase; id = 8.0; }
                }

                // vent pipe from the furnace up through the missing roof
                if (_Steam > 0.5)
                {
                    float y0 = floorY + 0.12;
                    float y1 = eaveW + 0.06;
                    float dV = sdCylY(p - float3(rfx, (y0 + y1) * 0.5, rfz + 0.02), 0.014, max((y1 - y0) * 0.5, 0.01));
                    if (dV < d) { d = dV; id = 12.0; }

                    float range = 0.22;
                    for (int j = 0; j < 2; j++)
                    {
                        float f = frac(tm * 0.25 + j * 0.5);
                        float3 c = float3(rfx + 0.012 * sin(f * 6.2831), y1 + 0.02 + f * range, rfz + 0.02);
                        float r = 0.012 + 0.028 * sin(f * 3.14159);
                        float puff = length(p - c) - r;
                        if (puff < d) { d = puff; id = 13.0; }
                    }
                }

                // conveyor across the front of the cutaway
                {
                    float cxm = WING_X0 + cw * 0.5;
                    float czm = WING_FZ + 0.03;
                    float belt = sdRoundBox(p - float3(cxm, floorY + 0.032, czm), float3(cw * 0.46, 0.007, 0.022), 0.004);
                    float legs2 = min(
                        sdRoundBox(p - float3(cxm - cw * 0.38, floorY + 0.014, czm), float3(0.008, 0.014, 0.018), 0.003),
                        sdRoundBox(p - float3(cxm + cw * 0.38, floorY + 0.014, czm), float3(0.008, 0.014, 0.018), 0.003));
                    if (belt < d) { d = belt; id = 9.0; }
                    if (legs2 < d) { d = legs2; id = 8.0; }
                }

                // ---------------- crushed glass pile (left yard) ----------------
                if (_GlassPile > 0.5)
                {
                    float3 pc = float3(-0.30, BASE_TOP + 0.018, PILE_Z);
                    float pile = sdEllipsoid(p - pc, float3(0.12, 0.055, 0.075));
                    pile = min(pile, sdEllipsoid(p - (pc + float3(-0.05, 0.040, -0.010)), float3(0.040, 0.035, 0.040)));
                    pile = min(pile, sdEllipsoid(p - (pc + float3( 0.04, 0.045,  0.020)), float3(0.038, 0.034, 0.038)));
                    pile = min(pile, sdEllipsoid(p - (pc + float3( 0.00, 0.060, -0.020)), float3(0.034, 0.030, 0.034)));
                    pile = min(pile, sdEllipsoid(p - (pc + float3(-0.09, 0.020,  0.030)), float3(0.030, 0.026, 0.030)));
                    pile *= 0.9;
                    if (pile < d) { d = pile; id = 10.0; }
                }

                // ---------------- sorting bins in the right yard ----------------
                float nY = floor(_YardBins + 0.5);
                for (int i = 0; i < 3; i++)
                {
                    if (i < nY)
                    {
                        float yx = 0.10 + i * 0.10;
                        float body = sdRoundBox(p - float3(yx, BASE_TOP + 0.05, PILE_Z), float3(0.04, 0.05, 0.032), 0.008);
                        float lid  = sdRoundBox(p - float3(yx, BASE_TOP + 0.106, PILE_Z), float3(0.043, 0.007, 0.035), 0.004);
                        float dYB = min(body, lid);
                        if (dYB < d) { d = dYB; id = 11.0; }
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

            // Rectangular 4-pane window centred at lp = (0,0), half size hs
            void ApplyWindow(inout float3 col, float2 lp, float2 hs)
            {
                float2 q = abs(lp) - hs;
                float m = max(q.x, q.y);
                if (m < 0.0)
                {
                    bool frame = m > -0.008;
                    bool bar = abs(lp.x) < 0.004;
                    float3 g = _GlassColor.rgb;
                    if (abs((lp.x - lp.y) - hs.x * 0.5) < 0.006)
                        g = lerp(g, float3(1, 1, 1), 0.5);
                    col = (frame || bar) ? _FrameColor.rgb : g;
                }
            }

            float3 LightDirWS()
            {
                float yaw = radians(_LightYaw);
                float pit = radians(_LightPitch);
                return float3(cos(pit) * sin(yaw), sin(pit), cos(pit) * cos(yaw));
            }

            float3 BinColor(float idx)
            {
                if (idx < 0.5) return _BinGreen.rgb;
                if (idx < 1.5) return _BinBrown.rgb;
                return _BinBlue.rgb;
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
                for (int k = 0; k < 110; k++)
                {
                    float3 pp = ro + rd * t;
                    if (any(abs(pp) > 0.505)) break;
                    h = Map(pp);
                    if (h.x < 0.0007) { hit = true; break; }
                    t += h.x;
                }
                if (!hit) discard;

                float3 p = ro + rd * t;
                float id = h.y;
                float3 n = CalcNormal(p);

                float3 nW = UnityObjectToWorldNormal(n);
                float3 L = normalize(LightDirWS());
                float3 V = normalize(UnityObjectToWorldDir(-rd));

                // building dimensions (same formulas as Map)
                float ww = _WingWidth;
                float wd = _WingDepth;
                float wh = _WingHeight;
                float wx1 = WING_X0 + ww;
                float eaveW = BASE_TOP + wh;
                float floorY = BASE_TOP + 0.03;
                float cw = min(_CutWidth, ww - 0.12);
                float cd = min(_CutDepth, wd - 0.10);
                float floors = floor(_TowerFloors + 0.5);
                float tw = _TowerWidth;
                float td = _TowerDepth;
                float th = floors * FLOOR_H + 0.05;
                float tcx = 0.43 - tw * 0.5;
                float tcz = 0.43 - td * 0.5;
                float towerTop = BASE_TOP + th;
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;
                float pulse = (_Animate > 0.5) ? (0.85 + 0.15 * sin(tm * 3.0)) : 1.0;
                float y = p.y;

                float rfx = WING_X0 + cw * 0.80;
                float rfz = WING_FZ + cd * 0.40;

                float3 col = _BaseColor.rgb;
                float glow = 0.0;
                float sparkle = 0.0;
                float glossMul = 1.0;

                // ---------------- ground plate ----------------
                if (Is(id, 0.0))
                {
                    col = _BaseColor.rgb;
                    if (n.y > 0.5)
                    {
                        bool inYard = abs(p.x) < 0.45 && p.z < WING_FZ + 0.03 && p.z > -0.46;
                        bool underB = p.x > WING_X0 - 0.03 && p.x < 0.46 && p.z > WING_FZ - 0.03 && p.z < 0.46;
                        if (inYard || underB)
                        {
                            col = _YardColor.rgb;
                            float gx = abs(frac(p.x * 4.0) - 0.5);
                            float gz = abs(frac(p.z * 4.0) - 0.5);
                            if (gx > 0.485 || gz > 0.485) col *= 0.88;
                        }
                    }
                }
                // ---------------- wing (outside + inside the cutaway) ----------------
                else if (Is(id, 1.0))
                {
                    bool inCut = (_Cutaway > 0.5) && p.x < WING_X0 + cw + 0.012 && p.z < WING_FZ + cd + 0.012 && y > floorY - 0.002;

                    if (inCut)
                    {
                        if (n.y > 0.5)
                        {
                            col = _FloorColor.rgb;
                            float gx = abs(frac(p.x * 7.0) - 0.5);
                            float gz = abs(frac(p.z * 7.0) - 0.5);
                            if (gx > 0.47 || gz > 0.47) col *= 0.82;
                            float dist = length(float2(p.x - rfx, p.z - rfz));
                            col += _FurnaceColor.rgb * 0.30 * pulse * (1.0 - smoothstep(0.0, 0.14, dist));
                        }
                        else
                        {
                            col = _InnerWallColor.rgb;
                            float band = floor((y - floorY) / 0.06);
                            col *= lerp(0.93, 1.0, fmod(band, 2.0));
                        }
                    }
                    else
                    {
                        bool isFront = n.z < -0.7;
                        col = _WallColor.rgb;
                        if (y < BASE_TOP + 0.035) col = _PlinthColor.rgb;
                        if (y > eaveW - 0.022) col = _TrimColor.rgb;

                        // ribbon windows on the intact part of the front wall
                        float N = floor(_WingWindows + 0.5);
                        if (isFront && N > 0.5)
                        {
                            float usable0 = ((_Cutaway > 0.5) ? (WING_X0 + cw + 0.04) : (WING_X0 + 0.04));
                            float usable1 = wx1 - 0.03;
                            float cellW = max(usable1 - usable0, 0.02) / N;
                            float cell = clamp(floor((p.x - usable0) / cellW), 0.0, N - 1.0);
                            float cxw = usable0 + cellW * (cell + 0.5);
                            float wy = BASE_TOP + wh * 0.50;
                            ApplyWindow(col, float2(p.x - cxw, y - wy), float2(min(cellW * 0.36, 0.05), min(0.04, wh * 0.2)));
                        }
                    }
                }
                // ---------------- tower ----------------
                else if (Is(id, 2.0))
                {
                    col = _TowerColor.rgb;
                    bool isFront = n.z < -0.7;
                    bool isSide = abs(n.x) > 0.7;

                    if (y < BASE_TOP + 0.03) col = _PlinthColor.rgb;
                    if (y > towerTop - 0.02) col = _TrimColor.rgb;

                    // floor lines
                    float yf = (y - (BASE_TOP + 0.04)) / FLOOR_H;
                    if (abs(frac(yf) ) < 0.045 || abs(frac(yf) - 1.0) < 0.045)
                        col *= 0.9;

                    // window grid on the front and side faces
                    if (isFront || isSide)
                    {
                        float cols = floor(_TowerCols + 0.5);
                        float faceHalf = isFront ? (tw * 0.5) : (td * 0.5);
                        float u = isFront ? (p.x - tcx) : (p.z - tcz);
                        float cellW = (faceHalf * 2.0 - 0.04) / cols;
                        float cell = clamp(floor((u + faceHalf - 0.02) / cellW), 0.0, cols - 1.0);
                        float cu = -faceHalf + 0.02 + cellW * (cell + 0.5);
                        float row = clamp(floor((y - (BASE_TOP + 0.04)) / FLOOR_H), 0.0, floors - 1.0);
                        float cy = BASE_TOP + 0.04 + FLOOR_H * (row + 0.5);
                        ApplyWindow(col, float2(u - cu, y - cy), float2(min(cellW * 0.34, 0.045), 0.032));
                    }
                }
                // ---------------- roofs ----------------
                else if (Is(id, 3.0))
                {
                    col = _RoofColor.rgb;
                    if (n.y < -0.5) col *= 0.65;
                    else if (abs(n.y) < 0.5) col = _RoofLipColor.rgb;
                    else
                    {
                        float gx = abs(frac(p.x * 6.0) - 0.5);
                        float gz = abs(frac(p.z * 6.0) - 0.5);
                        if (gx > 0.48 || gz > 0.48) col *= 0.92;
                    }
                }
                // ---------------- sign board with bottle symbol ----------------
                else if (Is(id, 4.0))
                {
                    col = _SignColor.rgb;
                    if (n.z < -0.7)
                    {
                        float sw = tw * 0.5 - 0.01;
                        float sh = 0.055;
                        float2 sp = float2(p.x - tcx, y - (towerTop + 0.10));
                        float edge = min(sw - abs(sp.x), sh - abs(sp.y));
                        if (edge < 0.005) col = lerp(col, float3(1, 1, 1), 0.7);

                        // bottle symbol on the left
                        float2 bq = sp - float2(-sw + 0.05, 0.0);
                        float body = sdBox2(bq - float2(0.0, -0.010), float2(0.017, 0.024));
                        float neck = sdBox2(bq - float2(0.0, 0.028), float2(0.007, 0.016));
                        float cap  = sdBox2(bq - float2(0.0, 0.046), float2(0.010, 0.004));
                        if (min(body, min(neck, cap)) < 0.0) col = _SignLetterColor.rgb;

                        // stylised text bars on the right
                        float bx0 = -sw + 0.10;
                        if (sp.x > bx0 && sp.x < sw - 0.025)
                        {
                            if (abs(sp.y - 0.020) < 0.007 || abs(sp.y + 0.002) < 0.007 ||
                                (abs(sp.y + 0.024) < 0.006 && sp.x < bx0 + (sw - 0.025 - bx0) * 0.6))
                                col = _SignLetterColor.rgb;
                        }
                    }
                    else
                    {
                        col *= 0.85;
                    }
                }
                // ---------------- crusher ----------------
                else if (Is(id, 5.0))
                {
                    col = _MachineColor.rgb;
                    if (y > floorY + 0.088 && n.y > 0.7) col *= 0.4;                 // dark hopper opening
                    if (abs(y - (floorY + 0.03)) < 0.006) col = _TrimColor.rgb;       // blue stripe
                }
                // ---------------- rotary furnace ----------------
                else if (Is(id, 6.0))
                {
                    col = _FurnaceColor.rgb;
                    float along = (p.z - rfz) / 0.10 + 0.5;
                    float ring = abs(frac(along * 3.0) - 0.5);
                    if (ring > 0.42) col = _FurnaceRingColor.rgb;
                    glow = (ring > 0.42) ? 0.0 : 1.0;
                    if (n.z < -0.7)                                                  // glowing end cap facing the camera
                    {
                        float r2 = length(float2(p.x - rfx, y - (floorY + 0.07)));
                        col = (r2 > 0.044) ? _FurnaceRingColor.rgb : lerp(_FurnaceColor.rgb, float3(1.0, 0.88, 0.40), 0.7);
                        glow = (r2 > 0.044) ? 0.0 : 1.8;
                    }
                }
                // ---------------- inside sorting bins ----------------
                else if (Is(id, 7.0))
                {
                    float idx = clamp(floor((p.x - WING_X0) / (cw / 3.0)), 0.0, 2.0);
                    col = BinColor(idx);
                    if (n.y > 0.7) col *= 0.45;                                       // open top
                    if (abs(y - (floorY + 0.075)) < 0.005) col = lerp(col, float3(1, 1, 1), 0.5);
                }
                // ---------------- metal ----------------
                else if (Is(id, 8.0))
                {
                    col = _MetalColor.rgb * 0.9;
                }
                // ---------------- conveyor ----------------
                else if (Is(id, 9.0))
                {
                    col = _ConveyorColor.rgb;
                    if (n.y > 0.5)
                    {
                        float stripe = step(0.5, frac(p.x * 14.0 - tm * 0.8));
                        col = lerp(_ConveyorColor.rgb, _ConveyorColor.rgb * 1.6, stripe);
                    }
                }
                // ---------------- crushed glass pile ----------------
                else if (Is(id, 10.0))
                {
                    col = _GlassPileColor.rgb;
                    glossMul = 2.2;
                    if (_Sparkle > 0.5)
                    {
                        float3 cell = floor(p * 70.0);
                        float hs = frac(sin(dot(cell, float3(12.9898, 78.233, 37.719))) * 43758.5453);
                        sparkle = step(0.975, hs) * (0.5 + 0.5 * sin(tm * 5.0 + hs * 100.0));
                    }
                }
                // ---------------- yard bins ----------------
                else if (Is(id, 11.0))
                {
                    float idx = clamp(floor((p.x - 0.05) / 0.10), 0.0, 2.0);
                    col = BinColor(idx);
                    if (y > BASE_TOP + 0.098) col *= 0.8;                             // lid
                }
                // ---------------- vent pipe ----------------
                else if (Is(id, 12.0))
                {
                    col = _MetalColor.rgb;
                }
                // ---------------- steam ----------------
                else
                {
                    col = _SmokeColor.rgb;
                }

                // ---------------- soft toon lighting ----------------
                bool isSteam = Is(id, 13.0);
                float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                float shadow = 1.0;
                if (_SoftShadows > 0.5 && !isSteam)
                    shadow = SoftShadow(p + n * 0.004, Lo);
                float ao = isSteam ? 1.0 : CalcAO(p, n);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;
                if (isSteam) lit = lerp(0.6, 1.0, lit);

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.6, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + V))), 48.0) * _Gloss * glossMul * lit;
                float specMask = (Is(id, 1.0) || Is(id, 2.0) || isSteam) ? 0.25 : 1.0;
                col += spec * specMask;

                col += _FurnaceColor.rgb * glow * 0.35 * pulse;   // furnace glows regardless of light
                col += sparkle * 0.9;                             // glass sparkle

                // write depth of the real hit point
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