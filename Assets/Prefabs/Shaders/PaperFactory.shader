// Toon Paper Recycling Factory - ToonHouse-style soft toon shading (companion to the Glass / Plastic factories).
// Built-in RP and URP. Put on a standard Unity Cube (scale 1,1,1).
// FRONT = -Z face. Layout (modelled on the reference illustration):
//   * gabled green-roof HALL (centre-left) with a big recycle symbol, a green "PAPER RECYCLING" sign,
//     an awning entrance with a control panel, and two striped chimneys with steam behind it
//   * low ANNEX at the left with a paper hopper on top and an INCLINE CONVEYOR carrying paper sheets down
//   * paper MACHINE (right): giant spinning paper roll in a steel frame on a platform, yellow gantry,
//     yellow railings and stairs, plus an output conveyor carrying paper stacks
//   * leaf-icon TANK with green bands and a railed top, arched pipes
//   * yard: green recycle dumpster of paper, cardboard boxes, strapped paper pallet, forklift,
//     bollards, zebra crossing, tree and bushes
Shader "Custom/ToonPaperFactory"
{
    Properties
    {
        [Header(Building Colors)]
        _WallColor      ("Wall / chimney body", Color) = (0.96, 0.90, 0.78, 1)
        _PlinthColor    ("Plinth",           Color) = (0.50, 0.52, 0.66, 1)
        _GreenColor     ("Green roof / trim", Color) = (0.30, 0.65, 0.26, 1)
        _FrameColor     ("Window frame",     Color) = (0.98, 0.96, 0.90, 1)
        _GlassColor     ("Window glass",     Color) = (0.35, 0.65, 0.95, 1)
        _SignColor      ("Sign board",       Color) = (0.24, 0.58, 0.28, 1)
        _SignLetterColor("Sign text / border", Color) = (0.98, 0.98, 0.96, 1)

        [Header(Machinery Colors)]
        _SteelColor     ("Steel (blue-grey)", Color) = (0.46, 0.48, 0.66, 1)
        _DarkColor      ("Dark metal / tyres", Color) = (0.16, 0.17, 0.22, 1)
        _YellowColor    ("Safety yellow",    Color) = (1.00, 0.72, 0.12, 1)
        _AwningColor    ("Awning",           Color) = (0.50, 0.54, 0.74, 1)
        _CabinetColor   ("Control panel",    Color) = (0.66, 0.68, 0.74, 1)
        _ConveyorColor  ("Conveyor belt",    Color) = (0.22, 0.22, 0.28, 1)

        [Header(Paper and Props)]
        _PaperColor     ("Paper",            Color) = (0.97, 0.95, 0.90, 1)
        _PaperShade     ("Paper shade lines", Color) = (0.80, 0.77, 0.72, 1)
        _ScrapColor     ("Paper scraps",     Color) = (0.88, 0.82, 0.74, 1)
        _TankColor      ("Tank body",        Color) = (0.96, 0.93, 0.85, 1)
        _CardboardColor ("Cardboard",        Color) = (0.80, 0.60, 0.38, 1)
        _WoodColor      ("Pallet wood",      Color) = (0.80, 0.52, 0.22, 1)
        _StrapColor     ("Pallet straps",    Color) = (0.95, 0.55, 0.15, 1)
        _BinGreen       ("Recycle dumpster", Color) = (0.28, 0.68, 0.32, 1)
        _LeafColor      ("Foliage light",    Color) = (0.40, 0.74, 0.26, 1)
        _LeafDark       ("Foliage dark",     Color) = (0.20, 0.50, 0.22, 1)
        _TrunkColor     ("Tree trunk",       Color) = (0.55, 0.36, 0.22, 1)
        _SteamColor     ("Steam",            Color) = (0.97, 0.97, 1.00, 1)
        _BaseColor      ("Ground curb",      Color) = (0.76, 0.68, 0.64, 1)
        _YardColor      ("Paved yard",       Color) = (0.52, 0.52, 0.62, 1)

        [Header(Details)]
        [Toggle] _Sign      ("Sign + recycle symbol", Float) = 1
        [Toggle] _Chimneys  ("Chimneys + steam", Float) = 1
        [Toggle] _Windows   ("Windows", Float) = 1
        [Toggle] _Railings  ("Railings + gantry", Float) = 1
        [Toggle] _Tank      ("Leaf tank + pipes", Float) = 1
        [Toggle] _Forklift  ("Forklift + paper pallet", Float) = 1
        [Toggle] _YardProps ("Dumpster, boxes, pallet, bollards", Float) = 1
        [Toggle] _Trees     ("Tree and bushes", Float) = 1
        [IntRange] _Stacks  ("Paper stacks on output conveyor", Range(0, 3)) = 3

        [Header(Animation)]
        [Toggle] _Animate ("Animate (paper roll, belts, stacks, steam)", Float) = 1
        _AnimSpeed ("Animation speed", Range(0, 3)) = 1

        [Header(Soft Toon Shading)]
        _LightYaw   ("Light yaw (degrees)",   Range(0, 360)) = 127
        _LightPitch ("Light pitch (degrees)", Range(5, 90))  = 58
        _ShadowColor ("Shadow tint", Color) = (0.62, 0.64, 0.88, 1)
        _ShadowThreshold ("Shadow threshold", Range(0, 1)) = 0.45
        _ShadowSoftness ("Shadow softness", Range(0.001, 0.5)) = 0.25
        _Gloss ("Gloss", Range(0, 1)) = 0.25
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

            float4 _WallColor, _PlinthColor, _GreenColor, _FrameColor, _GlassColor, _SignColor, _SignLetterColor;
            float4 _SteelColor, _DarkColor, _YellowColor, _AwningColor, _CabinetColor, _ConveyorColor;
            float4 _PaperColor, _PaperShade, _ScrapColor, _TankColor, _CardboardColor, _WoodColor, _StrapColor;
            float4 _BinGreen, _LeafColor, _LeafDark, _TrunkColor, _SteamColor, _BaseColor, _YardColor;
            float  _Sign, _Chimneys, _Windows, _Railings, _Tank, _Forklift, _YardProps, _Trees, _Stacks;
            float  _Animate, _AnimSpeed;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;

            static const float BASE_TOP = -0.42;   // top of the ground plate
            static const float HX0 = -0.30;        // hall x range
            static const float HX1 = 0.04;
            static const float HZ0 = -0.16;        // hall front face
            static const float HZ1 = 0.30;
            static const float WALL_H = 0.24;      // hall wall height
            static const float RISE = 0.14;        // gable rise above the eaves
            static const float PLAT_H = 0.09;      // machine platform height
            static const float MZ0 = -0.15;        // machine block front face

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

            float sdCylX(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.yz) - r, abs(p.x) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdEllipsoid(float3 p, float3 r)
            {
                return (length(p / r) - 1.0) * min(r.x, min(r.y, r.z));
            }

            // Upper half of a torus lying in the XY plane (a pipe arch). q is relative to the arch centre.
            float sdArch(float3 q, float R, float r)
            {
                float d = length(float2(length(q.xy) - R, q.z)) - r;
                return max(d, -q.y);
            }

            // cnt.x blocks along x (spacing sx) by cnt.y layers (spacing sy), standing on q.y = 0.
            float sdPaperStack(float3 q, float2 cnt, float sx, float sy, float3 hs)
            {
                float cx = clamp(floor(q.x / sx + cnt.x * 0.5), 0.0, cnt.x - 1.0);
                float lx = q.x - (cx + 0.5 - cnt.x * 0.5) * sx;
                float cy = clamp(floor(q.y / sy), 0.0, cnt.y - 1.0);
                float ly = q.y - (cy + 0.5) * sy;
                return sdRoundBox(float3(lx, ly, q.z), hs, 0.003);
            }

            bool Is(float a, float b)
            {
                return abs(a - b) < 0.5;
            }

            // Material ids: 0 ground, 1 wall, 2 roof/green trim, 3 sign, 4 steel, 5 paper, 6 paper roll,
            //   7 paper scraps, 8 conveyor belt, 9 chimney, 10 tank, 11 yellow, 12 dark metal,
            //   13 recycle dumpster, 14 cardboard, 15 foliage, 16 wood, 17 control panel, 18 steam,
            //   19 bollard, 20 awning
            float2 Map(float3 p)
            {
                float eaveY = BASE_TOP + WALL_H;
                float platTop = BASE_TOP + PLAT_H;
                float hcx = (HX0 + HX1) * 0.5;
                float hcz = (HZ0 + HZ1) * 0.5;
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;

                // ground plate
                float d = sdRoundBox(p - float3(0, -0.46, 0), float3(0.49, 0.04, 0.49), 0.02);
                float id = 0.0;

                // ---------------- hall (with garage entrance) and annex ----------------
                float dDoor = sdRoundBox(p - float3(-0.07, BASE_TOP + 0.0525, -0.11), float3(0.045, 0.0525, 0.07), 0.0);
                float dHall = sdRoundBox(p - float3(hcx, BASE_TOP + WALL_H * 0.5, hcz), float3(0.17, WALL_H * 0.5, 0.23), 0.004);
                dHall = max(dHall, -dDoor);
                float dAnnex = sdRoundBox(p - float3(-0.38, BASE_TOP + 0.085, -0.02), float3(0.08, 0.085, 0.16), 0.004);
                float dWalls = min(dHall, dAnnex);
                if (dWalls < d) { d = dWalls; id = 1.0; }

                float dFr = sdRoundBox(p - float3(-0.07, BASE_TOP + 0.058, HZ0 - 0.002), float3(0.056, 0.058, 0.012), 0.004);
                dFr = max(dFr, -dDoor);
                float dAnRoof = sdRoundBox(p - float3(-0.38, BASE_TOP + 0.178, -0.02), float3(0.085, 0.008, 0.165), 0.003);
                float dSteel0 = min(dFr, dAnRoof);
                if (dSteel0 < d) { d = dSteel0; id = 4.0; }

                // green eave ledge, gabled roof prism and ridge skylight
                float dLedge = sdRoundBox(p - float3(hcx, eaveY + 0.006, hcz), float3(0.182, 0.006, 0.24), 0.003);
                float3 rq = p - float3(hcx, eaveY, hcz);
                float2 rn = normalize(float2(RISE, 0.182));
                float dPl = dot(float2(abs(rq.x), rq.y) - float2(0.0, RISE), rn);
                float dRoof = max(max(dPl, -rq.y), abs(rq.z) - 0.23);
                float dSky = sdRoundBox(p - float3(hcx, eaveY + RISE + 0.008, -0.08), float3(0.03, 0.014, 0.03), 0.006);
                float dGreen = min(dLedge, min(dRoof, dSky));
                if (dGreen < d) { d = dGreen; id = 2.0; }

                if (_Sign > 0.5)
                {
                    float board = sdRoundBox(p - float3(hcx, BASE_TOP + 0.17, HZ0 - 0.006), float3(0.13, 0.036, 0.008), 0.005);
                    if (board < d) { d = board; id = 3.0; }
                }

                // awning over the entrance and control panel
                float dAw = sdRoundBox(p - float3(-0.07, BASE_TOP + 0.12, HZ0 - 0.028), float3(0.062, 0.007, 0.03), 0.003);
                if (dAw < d) { d = dAw; id = 20.0; }
                float dPanel = sdRoundBox(p - float3(0.005, BASE_TOP + 0.075, HZ0 - 0.006), float3(0.016, 0.03, 0.008), 0.004);
                if (dPanel < d) { d = dPanel; id = 17.0; }

                // paper stack waiting inside the entrance
                float dIn = sdPaperStack(p - float3(-0.07, BASE_TOP, -0.10), float2(1.0, 2.0), 0.02, 0.02, float3(0.03, 0.0095, 0.035));
                if (dIn < d) { d = dIn; id = 5.0; }

                // ---------------- chimneys with steam ----------------
                if (_Chimneys > 0.5)
                {
                    for (int ci = 0; ci < 2; ci++)
                    {
                        float2 cp = (ci == 0) ? float2(-0.11, 0.35) : float2(-0.01, 0.34);
                        float top = BASE_TOP + ((ci == 0) ? 0.52 : 0.46);
                        float3 cq = float3(p.x - cp.x, 0.0, p.z - cp.y);
                        float body = sdCylY(float3(cq.x, p.y - (BASE_TOP + top) * 0.5, cq.z), 0.03, (top - BASE_TOP) * 0.5);
                        float rim = sdCylY(float3(cq.x, p.y - (top - 0.009), cq.z), 0.036, 0.009);
                        float hole = sdCylY(float3(cq.x, p.y - top, cq.z), 0.023, 0.012);
                        float flare = sdCylY(float3(cq.x, p.y - (BASE_TOP + 0.02), cq.z), 0.037, 0.02);
                        float dCh = min(max(min(body, rim), -hole), flare);
                        if (dCh < d) { d = dCh; id = 9.0; }
                    }

                    float topC1 = BASE_TOP + 0.52;
                    for (int j = 0; j < 2; j++)
                    {
                        float f = frac(tm * 0.2 + j * 0.5);
                        float3 c = float3(-0.11 + 0.012 * sin(f * 6.2831), topC1 + 0.02 + f * 0.2, 0.35);
                        float r = 0.014 + 0.03 * sin(f * 3.14159);
                        float puff = length(p - c) - r;
                        if (puff < d) { d = puff; id = 18.0; }
                    }
                }

                // ---------------- hopper + incline conveyor (bounded) ----------------
                float dBL = sdRoundBox(p - float3(-0.28, BASE_TOP + 0.17, -0.17), float3(0.21, 0.15, 0.10), 0.0);
                if (dBL < 0.03)
                {
                    float2 cdir = normalize(float2(-0.24, 0.13));
                    float2 cper = float2(cdir.y, -cdir.x);
                    float2 cv = p.xy - float2(-0.24, BASE_TOP + 0.095);
                    float lu = dot(cv, cdir);
                    float lv = dot(cv, cper);
                    float zc = p.z + 0.22;

                    float dBelt = sdRoundBox(float3(lu, lv, zc), float3(0.137, 0.008, 0.032), 0.003);
                    if (dBelt < d) { d = dBelt; id = 8.0; }

                    float dRail = sdRoundBox(float3(lu, lv - 0.012, abs(zc) - 0.034), float3(0.137, 0.012, 0.004), 0.002);
                    float dLeg1 = sdRoundBox(float3(p.x + 0.17, p.y - (BASE_TOP + 0.024), abs(zc) - 0.028), float3(0.008, 0.024, 0.006), 0.002);
                    float dLeg2 = sdRoundBox(float3(p.x + 0.31, p.y - (BASE_TOP + 0.062), abs(zc) - 0.028), float3(0.008, 0.062, 0.006), 0.002);
                    float dSup = min(dRail, min(dLeg1, dLeg2));
                    if (dSup < d) { d = dSup; id = 4.0; }

                    // tapered hopper full of paper scraps
                    float hy0 = BASE_TOP + 0.184;
                    float hy1 = BASE_TOP + 0.28;
                    float tt = saturate((p.y - hy0) / (hy1 - hy0));
                    float hsc = lerp(0.55, 1.0, tt);
                    float3 hq = p - float3(-0.385, (hy0 + hy1) * 0.5, -0.14);
                    float dHp = sdRoundBox(float3(hq.x / hsc, hq.y, hq.z / hsc), float3(0.065, (hy1 - hy0) * 0.5, 0.065), 0.004) * hsc;
                    if (dHp < d) { d = dHp; id = 4.0; }
                    float dScr = sdEllipsoid(p - float3(-0.385, hy1, -0.14), float3(0.055, 0.022, 0.055));
                    dScr += 0.0025 * sin(p.x * 80.0 + 1.0) * sin(p.z * 80.0);
                    if (dScr < d) { d = dScr; id = 7.0; }
                }
                else
                {
                    d = min(d, dBL);
                }

                // ---------------- paper machine: block, stairs, roll, rails (bounded) ----------------
                float dBA = sdRoundBox(p - float3(0.18, -0.25, -0.09), float3(0.15, 0.17, 0.18), 0.0);
                if (dBA < 0.03)
                {
                    float dBlock = sdRoundBox(p - float3(0.18, BASE_TOP + 0.045, -0.035), float3(0.14, 0.045, 0.115), 0.004);
                    if (dBlock < d) { d = dBlock; id = 1.0; }

                    for (int st = 0; st < 3; st++)
                    {
                        float topH = PLAT_H - 0.0225 * (st + 1);
                        float3 stc = float3(0.095, BASE_TOP + topH * 0.5, MZ0 - 0.0175 - 0.035 * st);
                        float dS = sdRoundBox(p - stc, float3(0.035, topH * 0.5, 0.0175), 0.003);
                        if (dS < d) { d = dS; id = 4.0; }
                    }

                    // giant paper roll (axis along X) in a steel frame
                    float dRoll = sdCylX(p - float3(0.18, platTop + 0.082, -0.03), 0.07, 0.085);
                    if (dRoll < d) { d = dRoll; id = 6.0; }

                    float dPlate = sdRoundBox(float3(abs(p.x - 0.18) - 0.098, p.y - (platTop + 0.08), p.z + 0.03), float3(0.01, 0.085, 0.058), 0.004);
                    float dBear = sdCylX(float3(abs(p.x - 0.18) - 0.112, p.y - (platTop + 0.082), p.z + 0.03), 0.03, 0.01);
                    float dGuide = sdCylX(p - float3(0.18, platTop + 0.022, -0.105), 0.02, 0.088);
                    float dFrame = min(dPlate, min(dBear, dGuide));
                    if (dFrame < d) { d = dFrame; id = 4.0; }

                    // web of paper draping off the roll
                    float2 sdir = normalize(float2(-1.0, -0.35));
                    float2 sper = float2(-sdir.y, sdir.x);
                    float2 sv = float2(p.z + 0.115, p.y - (platTop + 0.045));
                    float dSheet = sdRoundBox(float3(p.x - 0.18, dot(sv, sper), dot(sv, sdir)), float3(0.085, 0.0025, 0.04), 0.001);
                    if (dSheet < d) { d = dSheet; id = 5.0; }

                    if (_Railings > 0.5)
                    {
                        // front rail of the platform
                        float dRF = min(sdRoundBox(p - float3(0.22, platTop + 0.07, MZ0 + 0.01), float3(0.09, 0.004, 0.004), 0.002),
                                        sdRoundBox(p - float3(0.22, platTop + 0.035, MZ0 + 0.01), float3(0.09, 0.003, 0.003), 0.001));
                        float lx = p.x - 0.22;
                        float lc = clamp(round(lx / 0.045), -2.0, 2.0);
                        dRF = min(dRF, sdRoundBox(float3(lx - lc * 0.045, p.y - (platTop + 0.035), p.z - (MZ0 + 0.01)), float3(0.004, 0.035, 0.004), 0.002));

                        // sloped stair rails + end posts
                        float2 rdir = normalize(float2(-0.105, -0.11));
                        float2 rper = float2(-rdir.y, rdir.x);
                        float2 rv = float2(p.z + 0.2025, p.y - (BASE_TOP + 0.10));
                        float dSr = sdRoundBox(float3(abs(p.x - 0.095) - 0.037, dot(rv, rper), dot(rv, rdir)), float3(0.003, 0.003, 0.076), 0.001);
                        float dPt1 = sdRoundBox(float3(abs(p.x - 0.095) - 0.037, p.y - (platTop + 0.0325), p.z - MZ0), float3(0.003, 0.0325, 0.003), 0.001);
                        float dPt2 = sdRoundBox(float3(abs(p.x - 0.095) - 0.037, p.y - (BASE_TOP + 0.0225), p.z + 0.255), float3(0.003, 0.0225, 0.003), 0.001);

                        // yellow gantry behind the roll
                        float dGp = sdRoundBox(float3(abs(p.x - 0.18) - 0.105, p.y - (platTop + 0.10), p.z - 0.05), float3(0.007, 0.10, 0.007), 0.002);
                        float dGb = sdRoundBox(p - float3(0.18, platTop + 0.20, 0.05), float3(0.112, 0.008, 0.014), 0.002);

                        float dYel = min(min(dRF, dSr), min(min(dPt1, dPt2), min(dGp, dGb)));
                        if (dYel < d) { d = dYel; id = 11.0; }
                    }
                }
                else
                {
                    d = min(d, dBA);
                }

                // ---------------- leaf tank and arched pipes (bounded) ----------------
                if (_Tank > 0.5)
                {
                    float dBB = sdRoundBox(p - float3(0.26, -0.185, 0.22), float3(0.235, 0.235, 0.105), 0.0);
                    if (dBB < 0.03)
                    {
                        float tTop = BASE_TOP + 0.41;
                        float dTk = sdCylY(p - float3(0.33, BASE_TOP + 0.215, 0.22), 0.07, 0.185) - 0.01;
                        if (dTk < d) { d = dTk; id = 10.0; }

                        float dBs = sdCylY(p - float3(0.33, BASE_TOP + 0.015, 0.22), 0.095, 0.015);
                        float dLid = sdCylY(p - float3(0.33, tTop + 0.006, 0.22), 0.07, 0.008);
                        float dP1 = sdCylY(p - float3(0.12, -0.24, 0.22), 0.018, 0.18);
                        float dA1 = sdArch(p - float3(0.18, -0.06, 0.22), 0.06, 0.018);
                        float dP2 = sdCylY(p - float3(0.24, -0.10, 0.22), 0.018, 0.04);
                        float dP3 = sdCylY(p - float3(0.46, -0.24, 0.22), 0.018, 0.18);
                        float dA2 = sdArch(p - float3(0.415, -0.06, 0.22), 0.045, 0.018);
                        float dSt = min(min(dBs, dLid), min(min(dP1, dA1), min(dP2, min(dP3, dA2))));
                        if (dSt < d) { d = dSt; id = 4.0; }

                        if (_Railings > 0.5)
                        {
                            float2 rq2 = p.xz - float2(0.33, 0.22);
                            float ra = atan2(rq2.y, rq2.x);
                            float sec = round(ra / 0.5236) * 0.5236;
                            float2 rr = float2(cos(sec) * rq2.x + sin(sec) * rq2.y, -sin(sec) * rq2.x + cos(sec) * rq2.y);
                            float dPost = sdRoundBox(float3(rr.x - 0.066, p.y - (tTop + 0.034), rr.y), float3(0.003, 0.02, 0.003), 0.001);
                            float dRingTop = length(float2(length(rq2) - 0.066, p.y - (tTop + 0.052))) - 0.0035;
                            float dRingMid = length(float2(length(rq2) - 0.066, p.y - (tTop + 0.034))) - 0.0025;
                            float dRl = min(dPost, min(dRingTop, dRingMid));
                            if (dRl < d) { d = dRl; id = 11.0; }
                        }
                    }
                    else
                    {
                        d = min(d, dBB);
                    }
                }

                // ---------------- output conveyor with paper stacks (bounded) ----------------
                float dBC = sdRoundBox(p - float3(0.40, BASE_TOP + 0.10, -0.05), float3(0.09, 0.065, 0.05), 0.0);
                if (dBC < 0.03)
                {
                    float belt = sdRoundBox(p - float3(0.40, BASE_TOP + 0.07, -0.05), float3(0.085, 0.008, 0.035), 0.003);
                    if (belt < d) { d = belt; id = 8.0; }

                    float cr = sdRoundBox(float3(p.x - 0.40, p.y - (BASE_TOP + 0.08), abs(p.z + 0.05) - 0.038), float3(0.085, 0.012, 0.004), 0.002);
                    float cl = sdRoundBox(float3(abs(p.x - 0.40) - 0.07, p.y - (BASE_TOP + 0.031), abs(p.z + 0.05) - 0.03), float3(0.007, 0.031, 0.006), 0.002);
                    float dCs = min(cr, cl);
                    if (dCs < d) { d = dCs; id = 4.0; }

                    float nS = floor(_Stacks + 0.5);
                    [loop]
                    for (int b = 0; b < 3; b++)
                    {
                        if (b < nS)
                        {
                            float f = frac(b / max(nS, 1.0) + tm * 0.43);
                            float bx = 0.345 + f * 0.115;
                            float dSk = sdPaperStack(p - float3(bx, BASE_TOP + 0.078, -0.05), float2(1.0, 2.0), 0.02, 0.024, float3(0.025, 0.011, 0.022));
                            if (dSk < d) { d = dSk; id = 5.0; }
                        }
                    }
                }
                else
                {
                    d = min(d, dBC);
                }

                // ---------------- forklift with a stack of paper (bounded) ----------------
                if (_Forklift > 0.5)
                {
                    float fx = 0.38;
                    float dBD = sdRoundBox(p - float3(fx, BASE_TOP + 0.07, -0.325), float3(0.06, 0.07, 0.10), 0.0);
                    if (dBD < 0.03)
                    {
                        float3 q = p - float3(fx, BASE_TOP, 0.0);

                        float dBody = sdRoundBox(q - float3(0, 0.032, -0.285), float3(0.032, 0.020, 0.042), 0.006);
                        float dCw   = sdRoundBox(q - float3(0, 0.040, -0.245), float3(0.030, 0.026, 0.012), 0.005);
                        float dY = min(dBody, dCw);
                        if (dY < d) { d = dY; id = 11.0; }

                        float dRf   = sdRoundBox(q - float3(0, 0.103, -0.285), float3(0.034, 0.003, 0.034), 0.002);
                        float dPost = sdRoundBox(float3(abs(q.x) - 0.028, q.y - 0.077, abs(q.z + 0.285) - 0.025), float3(0.002, 0.026, 0.002), 0.001);
                        float dMast = sdRoundBox(float3(abs(q.x) - 0.022, q.y - 0.06, q.z + 0.335), float3(0.004, 0.05, 0.004), 0.001);
                        float dMb   = sdRoundBox(q - float3(0, 0.108, -0.335), float3(0.026, 0.004, 0.004), 0.001);
                        float dWh   = sdCylX(float3(abs(q.x) - 0.036, q.y - 0.014, abs(q.z + 0.28) - 0.02), 0.014, 0.006);
                        float dDk = min(min(dRf, dPost), min(dMast, min(dMb, dWh)));
                        if (dDk < d) { d = dDk; id = 12.0; }

                        float dFork = sdRoundBox(float3(abs(q.x) - 0.016, q.y - 0.007, q.z + 0.372), float3(0.005, 0.004, 0.032), 0.001);
                        if (dFork < d) { d = dFork; id = 4.0; }
                        float dPal = sdRoundBox(q - float3(0, 0.018, -0.372), float3(0.036, 0.010, 0.034), 0.002);
                        if (dPal < d) { d = dPal; id = 16.0; }

                        float dFs = sdPaperStack(q - float3(0, 0.028, -0.372), float2(1.0, 3.0), 0.06, 0.026, float3(0.030, 0.012, 0.028));
                        if (dFs < d) { d = dFs; id = 5.0; }
                    }
                    else
                    {
                        d = min(d, dBD);
                    }
                }

                // ---------------- yard props ----------------
                if (_YardProps > 0.5)
                {
                    // dumpster + cardboard boxes (bounded)
                    float dBE = sdRoundBox(p - float3(-0.30, BASE_TOP + 0.06, -0.31), float3(0.19, 0.07, 0.07), 0.0);
                    if (dBE < 0.03)
                    {
                        float dBin = sdRoundBox(p - float3(-0.38, BASE_TOP + 0.04, -0.30), float3(0.07, 0.04, 0.045), 0.006);
                        if (dBin < d) { d = dBin; id = 13.0; }
                        float dHeap = sdEllipsoid(p - float3(-0.38, BASE_TOP + 0.08, -0.30), float3(0.06, 0.02, 0.038));
                        dHeap += 0.0025 * sin(p.x * 80.0 + 1.0) * sin(p.z * 80.0);
                        if (dHeap < d) { d = dHeap; id = 7.0; }

                        float dB1 = sdRoundBox(p - float3(-0.255, BASE_TOP + 0.022, -0.35), float3(0.03, 0.022, 0.03), 0.003);
                        float dB2 = sdRoundBox(p - float3(-0.205, BASE_TOP + 0.02, -0.33), float3(0.026, 0.02, 0.026), 0.003);
                        float dB3 = sdRoundBox(p - float3(-0.205, BASE_TOP + 0.058, -0.33), float3(0.022, 0.018, 0.022), 0.003);
                        float dBx = min(dB1, min(dB2, dB3));
                        if (dBx < d) { d = dBx; id = 14.0; }
                    }
                    else
                    {
                        d = min(d, dBE);
                    }

                    // strapped pallet of paper (bounded)
                    float dBF = sdRoundBox(p - float3(-0.05, BASE_TOP + 0.06, -0.33), float3(0.08, 0.07, 0.055), 0.0);
                    if (dBF < 0.03)
                    {
                        float dPalA = sdRoundBox(p - float3(-0.05, BASE_TOP + 0.01, -0.33), float3(0.075, 0.01, 0.05), 0.002);
                        if (dPalA < d) { d = dPalA; id = 16.0; }
                        float dStk = sdPaperStack(p - float3(-0.05, BASE_TOP + 0.02, -0.33), float2(2.0, 2.0), 0.066, 0.036, float3(0.031, 0.017, 0.044));
                        if (dStk < d) { d = dStk; id = 5.0; }
                    }
                    else
                    {
                        d = min(d, dBF);
                    }

                    // bollards
                    for (int bi = 0; bi < 3; bi++)
                    {
                        float2 bp = (bi == 0) ? float2(-0.45, -0.40) : ((bi == 1) ? float2(-0.05, -0.44) : float2(0.17, -0.44));
                        float3 bq = p - float3(bp.x, BASE_TOP, bp.y);
                        float dBo = min(sdCylY(bq - float3(0, 0.025, 0), 0.015, 0.025), length(bq - float3(0, 0.05, 0)) - 0.015);
                        if (dBo < d) { d = dBo; id = 19.0; }
                    }
                }

                // ---------------- tree and bushes ----------------
                if (_Trees > 0.5)
                {
                    float dTr = sdCylY(p - float3(-0.45, BASE_TOP + 0.06, -0.24), 0.011, 0.06);
                    if (dTr < d) { d = dTr; id = 16.0; }

                    float bump = 0.003 * sin(p.x * 90.0) * sin(p.y * 90.0) * sin(p.z * 90.0);
                    float dCan = length(p - float3(-0.45, BASE_TOP + 0.155, -0.25)) - 0.04;
                    dCan = min(dCan, length(p - float3(-0.44, BASE_TOP + 0.19, -0.22)) - 0.035);
                    dCan = min(dCan, length(p - float3(-0.43, BASE_TOP + 0.13, -0.27)) - 0.03);
                    dCan += bump;

                    for (int bu = 0; bu < 5; bu++)
                    {
                        float3 bs = (bu == 0) ? float3(0.05, -0.29, 0.028)
                                  : ((bu == 1) ? float3(0.09, -0.315, 0.022)
                                  : ((bu == 2) ? float3(0.46, -0.17, 0.030)
                                  : ((bu == 3) ? float3(0.44, -0.195, 0.022) : float3(-0.44, 0.22, 0.035))));
                        float3 bc = float3(bs.x, BASE_TOP + bs.z * 0.7, bs.y);
                        float dBu = length((p - bc) * float3(1.0, 1.15, 1.0)) - bs.z;
                        dCan = min(dCan, dBu + bump);
                    }
                    if (dCan < d) { d = dCan; id = 15.0; }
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

            // Rectangular 4-pane window centred at lp = (0,0), half size hs
            void ApplyWindow(inout float3 col, float2 lp, float2 hs)
            {
                float2 q = abs(lp) - hs;
                float m = max(q.x, q.y);
                if (m < 0.0)
                {
                    bool frame = m > -0.007;
                    bool bar = abs(lp.x) < 0.0035;
                    float3 g = _GlassColor.rgb;
                    if (abs((lp.x - lp.y) - hs.x * 0.5) < 0.006)
                        g = lerp(g, float3(1, 1, 1), 0.5);
                    col = (frame || bar) ? _FrameColor.rgb : g;
                }
            }

            // Recycle-style ring: three arrow arcs with tapered heads. q is relative to the symbol centre.
            float RecycleMask(float2 q, float R, float th)
            {
                float a = atan2(q.y, q.x) * 0.15915494 + 0.5;
                float seg = frac(a * 3.0);
                float w = th;
                if (seg > 0.78) w = th * 2.1 * (1.0 - (seg - 0.78) / 0.22);
                if (seg < 0.10) w = 0.0;
                return (abs(length(q) - R) < w) ? 1.0 : 0.0;
            }

            // Blocky stylised lettering: a row of `cells` letters, each cw wide, hy half-height.
            float TextRow(float2 q, float cells, float cw, float hy, float seed)
            {
                if (q.x < 0.0 || q.x > cells * cw || abs(q.y) > hy) return 0.0;
                float ci = floor(q.x / cw);
                float u = frac(q.x / cw);
                float v = q.y / hy;
                float rv = frac(sin((ci + seed) * 12.9898) * 43758.5453);
                bool lstem = (u > 0.16 && u < 0.38);
                bool rstem = (u > 0.62 && u < 0.84 && rv > 0.35);
                bool topb  = (u > 0.16 && u < 0.84 && abs(v) > 0.62 && rv > 0.2);
                bool midb  = (u > 0.16 && u < 0.84 && abs(v) < 0.22 && rv > 0.5);
                return (lstem || rstem || topb || midb) ? 1.0 : 0.0;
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
                if (!hit) discard;

                float3 p = ro + rd * t;
                float id = h.y;
                float3 n = CalcNormal(p);

                float3 nW = UnityObjectToWorldNormal(n);
                float3 L = normalize(LightDirWS());
                float3 V = normalize(UnityObjectToWorldDir(-rd));

                float eaveY = BASE_TOP + WALL_H;
                float platTop = BASE_TOP + PLAT_H;
                float hcx = (HX0 + HX1) * 0.5;
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;
                float pulse = (_Animate > 0.5) ? (0.85 + 0.15 * sin(tm * 3.0)) : 1.0;
                float y = p.y;
                float yy = y - BASE_TOP;

                float3 col = _BaseColor.rgb;
                float3 emis = float3(0, 0, 0);
                float glossMul = 1.0;

                // ---------------- ground plate ----------------
                if (Is(id, 0.0))
                {
                    col = _BaseColor.rgb;
                    if (n.y > 0.5)
                    {
                        bool onYard = abs(p.x) < 0.455 && abs(p.z) < 0.455;
                        if (onYard)
                        {
                            col = _YardColor.rgb;
                            float gx = abs(frac(p.x * 4.0) - 0.5);
                            float gz = abs(frac(p.z * 4.0) - 0.5);
                            if (gx > 0.485 || gz > 0.485) col *= 0.9;

                            // yellow lane lines
                            if (abs(p.z + 0.26) < 0.005 && p.x > -0.16 && p.x < 0.05) col = _YellowColor.rgb;
                            if (abs(p.x + 0.16) < 0.005 && p.z < -0.26 && p.z > -0.40) col = _YellowColor.rgb;
                            // zebra crossing
                            if (p.x > -0.30 && p.x < -0.14 && p.z < -0.39 && p.z > -0.455 && frac(p.x * 18.0) < 0.5)
                                col = lerp(col, float3(0.96, 0.92, 0.82), 0.85);
                            // dark floor inside the entrance
                            if (abs(p.x + 0.07) < 0.046 && p.z > HZ0 && p.z < -0.04) col *= 0.4;
                        }
                    }
                }
                // ---------------- walls (hall, annex, machine block) ----------------
                else if (Is(id, 1.0))
                {
                    bool isFront = n.z < -0.7;
                    bool isLeft = n.x < -0.7;
                    col = _WallColor.rgb;
                    if (yy < 0.025) col = _PlinthColor.rgb;

                    bool isBlock = p.x > 0.035 && p.z > MZ0 - 0.01 && p.z < 0.09 && yy < PLAT_H + 0.01;
                    if (isBlock)
                    {
                        if (n.y > 0.7)
                        {
                            col = _SteelColor.rgb * 1.1;
                            float gx = abs(frac(p.x * 10.0) - 0.5);
                            float gz = abs(frac(p.z * 10.0) - 0.5);
                            if (gx > 0.47 || gz > 0.47) col *= 0.88;
                        }
                        if (_Windows > 0.5 && isFront && p.z < MZ0 + 0.01)
                            ApplyWindow(col, float2(p.x - 0.20, yy - 0.045), float2(0.028, 0.018));
                    }
                    else
                    {
                        // entrance tunnel interior
                        if (abs(p.x + 0.07) < 0.047 && yy < 0.107 && p.z > HZ0 + 0.004)
                            col = _DarkColor.rgb * 0.8;

                        if (_Windows > 0.5)
                        {
                            if (isFront && p.x < -0.31 && p.z < -0.17)
                                ApplyWindow(col, float2(p.x + 0.43, yy - 0.095), float2(0.026, 0.026));
                            if (isLeft && p.x < -0.40)
                                ApplyWindow(col, float2(p.z + 0.02, yy - 0.095), float2(0.04, 0.026));
                            if (isLeft && p.x > -0.31)
                                ApplyWindow(col, float2(p.z - 0.22, yy - 0.12), float2(0.03, 0.03));
                        }
                    }
                }
                // ---------------- roof, gable end, ledge, skylight ----------------
                else if (Is(id, 2.0))
                {
                    bool isGable = abs(n.z) > 0.7 && y > eaveY + 0.012 && y < eaveY + RISE - 0.01;
                    if (isGable)
                    {
                        col = _WallColor.rgb;
                        if (n.z < -0.7 && _Sign > 0.5)
                        {
                            float2 sp = float2(p.x - hcx, y - (eaveY + 0.055));
                            if (RecycleMask(sp, 0.04, 0.011) > 0.5) col = _GreenColor.rgb;
                        }
                    }
                    else if (n.y < -0.5)
                    {
                        col = _GreenColor.rgb * 0.7;
                    }
                    else
                    {
                        col = _GreenColor.rgb;
                        if (n.y > 0.2 && abs(frac(p.z * 5.0) - 0.5) > 0.47) col *= 0.88;
                        if (y > eaveY + RISE && n.y > 0.7) col *= 0.85;
                    }
                }
                // ---------------- sign board ----------------
                else if (Is(id, 3.0))
                {
                    col = _SignColor.rgb;
                    if (n.z < -0.7)
                    {
                        float2 sp = float2(p.x - hcx, yy - 0.17);
                        float edge = min(0.125 - abs(sp.x), 0.031 - abs(sp.y));
                        if (edge < 0.006) col = _SignLetterColor.rgb;

                        float t1 = TextRow(sp - float2(-0.075, 0.0135), 5.0, 0.030, 0.0105, 3.0);
                        float t2 = TextRow(sp - float2(-0.1161, -0.0135), 9.0, 0.0258, 0.0105, 11.0);
                        if (t1 + t2 > 0.5) col = _SignLetterColor.rgb;
                    }
                    else
                    {
                        col *= 0.85;
                    }
                }
                // ---------------- steel (frames, stairs, hopper, pipes) ----------------
                else if (Is(id, 4.0))
                {
                    col = _SteelColor.rgb;
                    if (n.y > 0.7)
                    {
                        float gx = abs(frac(p.x * 10.0) - 0.5);
                        float gz = abs(frac(p.z * 10.0) - 0.5);
                        col *= 1.08;
                        if (gx > 0.47 || gz > 0.47) col *= 0.9;
                    }
                    // hazard stripes on the hopper front
                    if (n.z < -0.5 && p.x < -0.33 && p.z < -0.18 && y > BASE_TOP + 0.187 && y < BASE_TOP + 0.22)
                        col = (frac((p.x + y) * 16.0) < 0.5) ? _YellowColor.rgb : _DarkColor.rgb;
                }
                // ---------------- paper (stacks, web) ----------------
                else if (Is(id, 5.0))
                {
                    col = _PaperColor.rgb;
                    if (abs(n.y) < 0.7)
                        col = lerp(_PaperShade.rgb, _PaperColor.rgb, step(0.25, frac(yy * 150.0)));
                    // orange straps on the yard pallet
                    if (abs(abs(p.x + 0.05) - 0.021) < 0.0035 && p.z < -0.27 && p.z > -0.39 && yy > 0.02 && yy < 0.095)
                        col = _StrapColor.rgb;
                }
                // ---------------- giant paper roll ----------------
                else if (Is(id, 6.0))
                {
                    float2 rv = float2(y - (platTop + 0.082), p.z + 0.03);
                    float ang = atan2(rv.y, rv.x);
                    col = _PaperColor.rgb;
                    float seam = step(0.93, frac(ang * 0.15915494 * 30.0 + tm * 0.4));
                    col = lerp(col, _PaperShade.rgb, seam * 0.7);
                    if (abs(n.x) > 0.7)
                    {
                        float r = length(rv);
                        float s = frac(r * 75.0 + ang * 0.15915494);
                        col = lerp(_PaperShade.rgb, _PaperColor.rgb, step(0.3, s));
                    }
                }
                // ---------------- paper scraps ----------------
                else if (Is(id, 7.0))
                {
                    float3 cell = floor(p * 45.0);
                    float hs = frac(sin(dot(cell, float3(12.9898, 78.233, 37.719))) * 43758.5453);
                    col = lerp(_ScrapColor.rgb, _PaperColor.rgb, hs);
                    if (hs < 0.22) col = _PaperShade.rgb * 0.95;
                    glossMul = 0.2;
                }
                // ---------------- conveyor belts ----------------
                else if (Is(id, 8.0))
                {
                    col = _ConveyorColor.rgb;
                    if (n.y > 0.5)
                    {
                        if (p.x < -0.08)
                        {
                            // incline: paper sheets sliding down towards the entrance
                            float2 cdir = normalize(float2(-0.24, 0.13));
                            float lu = dot(p.xy - float2(-0.24, BASE_TOP + 0.095), cdir);
                            float sh = frac(lu * 9.0 + tm * 0.55);
                            if (sh < 0.55 && abs(p.z + 0.22) < 0.024)
                            {
                                col = _PaperColor.rgb;
                                col = lerp(col, _PaperShade.rgb, step(0.82, frac(p.z * 90.0)) * 0.8);
                            }
                            else
                            {
                                col = lerp(_ConveyorColor.rgb, _ConveyorColor.rgb * 1.4, step(0.5, frac(lu * 22.0)));
                            }
                        }
                        else
                        {
                            float stripe = step(0.5, frac(p.x * 16.0 - tm * 0.8));
                            col = lerp(_ConveyorColor.rgb, _ConveyorColor.rgb * 1.6, stripe);
                        }
                    }
                }
                // ---------------- chimneys ----------------
                else if (Is(id, 9.0))
                {
                    bool c1 = p.x < -0.06;
                    float2 cp = c1 ? float2(-0.11, 0.35) : float2(-0.01, 0.34);
                    float ctop = BASE_TOP + (c1 ? 0.52 : 0.46);
                    col = _WallColor.rgb;
                    if (yy < 0.045) col = _SteelColor.rgb;
                    if (y > ctop - 0.115 && y < ctop - 0.075) col = _GreenColor.rgb;
                    if (y > ctop - 0.018) col = _SteelColor.rgb * 0.6;
                    if (length(p.xz - cp) < 0.026 && y > ctop - 0.014) col = _DarkColor.rgb * 0.5;
                }
                // ---------------- leaf tank ----------------
                else if (Is(id, 10.0))
                {
                    col = _TankColor.rgb;
                    if ((yy > 0.30 && yy < 0.335) || (yy > 0.045 && yy < 0.085)) col = _GreenColor.rgb;
                    if (n.z < -0.4 && abs(p.x - 0.33) < 0.055)
                    {
                        float2 lq = float2(p.x - 0.33, yy - 0.19);
                        float u = (lq.x + lq.y) * 0.7071;
                        float v = (lq.y - lq.x) * 0.7071;
                        if ((u * u) / (0.042 * 0.042) + (v * v) / (0.019 * 0.019) < 1.0)
                        {
                            col = _GreenColor.rgb;
                            if (abs(v) < 0.0015 && abs(u) < 0.04) col = _TankColor.rgb;
                        }
                    }
                }
                // ---------------- safety yellow ----------------
                else if (Is(id, 11.0))
                {
                    col = _YellowColor.rgb;
                }
                // ---------------- dark metal ----------------
                else if (Is(id, 12.0))
                {
                    col = _DarkColor.rgb;
                }
                // ---------------- recycle dumpster ----------------
                else if (Is(id, 13.0))
                {
                    col = _BinGreen.rgb;
                    if (n.z < -0.7)
                    {
                        float2 rq = float2(p.x + 0.38, yy - 0.04);
                        if (RecycleMask(rq, 0.02, 0.005) > 0.5) col = float3(0.96, 0.98, 0.95);
                    }
                }
                // ---------------- cardboard ----------------
                else if (Is(id, 14.0))
                {
                    col = _CardboardColor.rgb;
                    if (n.y > 0.7 && (abs(p.x + 0.255) < 0.004 || abs(p.x + 0.205) < 0.004)) col *= 0.85;
                }
                // ---------------- foliage ----------------
                else if (Is(id, 15.0))
                {
                    float tone = saturate(n.y * 0.6 + 0.5);
                    col = lerp(_LeafDark.rgb, _LeafColor.rgb, tone);
                    float3 cell = floor(p * 40.0);
                    float hs = frac(sin(dot(cell, float3(12.9898, 78.233, 37.719))) * 43758.5453);
                    col *= lerp(0.9, 1.08, hs);
                }
                // ---------------- wood (pallets, trunk) ----------------
                else if (Is(id, 16.0))
                {
                    bool isTrunk = p.x < -0.42 && p.z > -0.26 && p.z < -0.22;
                    col = isTrunk ? _TrunkColor.rgb : _WoodColor.rgb * lerp(0.8, 1.0, step(0.2, frac(p.x * 22.0)));
                }
                // ---------------- control panel ----------------
                else if (Is(id, 17.0))
                {
                    col = _CabinetColor.rgb;
                    if (n.z < -0.7)
                    {
                        float2 cq = float2(p.x - 0.005, yy - 0.075);
                        float2 sq = abs(cq - float2(0.0, 0.012)) - float2(0.011, 0.011);
                        if (max(sq.x, sq.y) < 0.0) col = float3(0.20, 0.55, 0.62);
                        if (length(cq - float2(-0.006, -0.018)) < 0.0042)
                        {
                            col = float3(0.2, 0.9, 0.3);
                            emis += float3(0.2, 0.9, 0.3) * 0.5 * pulse;
                        }
                        if (length(cq - float2(0.006, -0.018)) < 0.0042)
                        {
                            col = float3(1.0, 0.6, 0.15);
                            emis += float3(1.0, 0.6, 0.15) * 0.5 * pulse;
                        }
                    }
                }
                // ---------------- steam ----------------
                else if (Is(id, 18.0))
                {
                    col = _SteamColor.rgb;
                }
                // ---------------- bollards ----------------
                else if (Is(id, 19.0))
                {
                    col = _YellowColor.rgb;
                    if (yy < 0.014) col = _DarkColor.rgb;
                    else if (yy > 0.026 && yy < 0.034) col = _DarkColor.rgb;
                    else if (yy > 0.045) col = float3(0.88, 0.84, 0.74);
                }
                // ---------------- awning ----------------
                else
                {
                    col = _AwningColor.rgb * lerp(0.85, 1.0, step(0.5, frac(p.x * 30.0)));
                }

                // ---------------- soft toon lighting ----------------
                bool isSteam = Is(id, 18.0);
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
                float specMask = (Is(id, 0.0) || Is(id, 1.0) || Is(id, 2.0) || Is(id, 5.0) || Is(id, 6.0) || Is(id, 15.0) || isSteam) ? 0.2 : 1.0;
                col += spec * specMask;

                col += emis;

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
