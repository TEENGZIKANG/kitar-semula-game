// Toon Aluminium Recycling Factory (cutaway) - ToonHouse-style soft toon shading.
// Built-in RP and URP. Put on a standard Unity Cube (scale 1,1,1).
// FRONT = -Z face (like ToonHouse). The cutaway is the front-left corner: it opens the
// building so you can see the glowing furnace, conveyor, tanks and pipes inside.
// Outside: blue/grey hall, glass windows, "AL" sign, roof units, chimney with smoke,
// and a row of storage tanks in the yard.
Shader "Custom/ToonAluminiumFactory"
{
    Properties
    {
        [Header(Building Colors)]
        _WallLowerColor ("Wall lower",       Color) = (0.62, 0.67, 0.75, 1)
        _WallUpperColor ("Wall upper (blue)", Color) = (0.28, 0.52, 0.88, 1)
        _PlinthColor    ("Plinth",           Color) = (0.45, 0.49, 0.57, 1)
        _RoofColor      ("Roof",             Color) = (0.82, 0.85, 0.90, 1)
        _RoofTrimColor  ("Roof trim (blue)", Color) = (0.25, 0.48, 0.85, 1)
        _GlassColor     ("Glass",            Color) = (0.75, 0.88, 0.97, 1)
        _FrameColor     ("Window frame",     Color) = (0.95, 0.96, 0.98, 1)
        _SignColor      ("Sign plate",       Color) = (0.22, 0.42, 0.80, 1)
        _SignLetterColor("Sign letters",     Color) = (0.97, 0.97, 1.00, 1)

        [Header(Inside Colors)]
        _FloorColor     ("Inside floor",     Color) = (0.30, 0.31, 0.36, 1)
        _InnerWallColor ("Inside wall",      Color) = (0.50, 0.52, 0.58, 1)
        _FurnaceColor   ("Furnace (glowing)", Color) = (1.00, 0.50, 0.12, 1)
        _FurnaceRingColor("Furnace rings",   Color) = (0.30, 0.30, 0.35, 1)
        _MetalColor     ("Metal / supports", Color) = (0.62, 0.66, 0.73, 1)
        _ConveyorColor  ("Conveyor belt",    Color) = (0.22, 0.23, 0.28, 1)
        _PipeColor      ("Pipes",            Color) = (0.70, 0.74, 0.80, 1)

        [Header(Yard Colors)]
        _TankColor      ("Storage tanks",    Color) = (0.74, 0.78, 0.84, 1)
        _ChimneyColor   ("Chimney",          Color) = (0.55, 0.58, 0.66, 1)
        _SmokeColor     ("Smoke",            Color) = (0.97, 0.97, 1.00, 1)
        _BaseColor      ("Ground plate",     Color) = (0.78, 0.80, 0.85, 1)
        _YardColor      ("Concrete yard",    Color) = (0.62, 0.65, 0.72, 1)

        [Header(Size)]
        _HallWidth  ("Hall width",  Range(0.5, 0.9))  = 0.78
        _HallDepth  ("Hall depth",  Range(0.35, 0.7)) = 0.50
        _HallHeight ("Hall height", Range(0.2, 0.4))  = 0.30

        [Header(Cutaway)]
        [Toggle] _Cutaway ("Cutaway (front-left)", Float) = 1
        _CutWidth ("Cutaway width", Range(0.15, 0.55)) = 0.34
        _CutDepth ("Cutaway depth", Range(0.15, 0.45)) = 0.27

        [Header(Details)]
        [IntRange] _WindowCount ("Windows (front + side)", Range(0, 5)) = 3
        [Toggle] _Sign      ("AL sign", Float) = 1
        [Toggle] _RoofUnits ("Roof units", Float) = 1
        [Toggle] _Chimney   ("Chimney", Float) = 1
        [Toggle] _Smoke     ("Smoke", Float) = 1
        [IntRange] _TankCount ("Yard tanks", Range(0, 4)) = 3

        [Header(Animation)]
        [Toggle] _Animate ("Animate (furnace glow, conveyor, smoke)", Float) = 1
        _AnimSpeed ("Animation speed", Range(0, 3)) = 1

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

            float4 _WallLowerColor, _WallUpperColor, _PlinthColor, _RoofColor, _RoofTrimColor;
            float4 _GlassColor, _FrameColor, _SignColor, _SignLetterColor;
            float4 _FloorColor, _InnerWallColor, _FurnaceColor, _FurnaceRingColor;
            float4 _MetalColor, _ConveyorColor, _PipeColor;
            float4 _TankColor, _ChimneyColor, _SmokeColor, _BaseColor, _YardColor;
            float  _HallWidth, _HallDepth, _HallHeight;
            float  _Cutaway, _CutWidth, _CutDepth;
            float  _WindowCount, _Sign, _RoofUnits, _Chimney, _Smoke, _TankCount;
            float  _Animate, _AnimSpeed;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;

            static const float BASE_TOP = -0.42;   // top of the ground plate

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

            float sdCylX(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.yz) - r, abs(p.x) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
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

            float sdSeg2(float2 p, float2 a, float2 b)
            {
                float2 pa = p - a;
                float2 ba = b - a;
                float h = saturate(dot(pa, ba) / dot(ba, ba));
                return length(pa - ba * h);
            }

            bool Is(float a, float b)
            {
                return abs(a - b) < 0.5;
            }

            // Material ids: 0 ground, 1 hall, 2 roof, 3 roof unit, 4 chimney, 5 furnace,
            //               6 metal supports, 7 tank, 8 conveyor, 9 pipe, 10 smoke
            float2 Map(float3 p)
            {
                float hx = _HallWidth * 0.5;
                float hz = _HallDepth * 0.5;
                float hcz = 0.43 - hz;
                float wh = _HallHeight;
                float eave = BASE_TOP + wh;
                float frontZ = hcz - hz;
                float floorY = BASE_TOP + 0.03;
                float cw = min(_CutWidth, 2.0 * hx - 0.12);
                float cd = min(_CutDepth, 2.0 * hz - 0.10);
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;
                bool cutOn = _Cutaway > 0.5;

                // ground plate
                float d = sdRoundBox(p - float3(0, -0.46, 0), float3(0.49, 0.04, 0.49), 0.02);
                float id = 0.0;

                // cutaway box (front-left corner, from the inside floor upwards)
                float cx0 = -hx - 0.02;
                float cx1 = -hx + cw;
                float cz0 = frontZ - 0.02;
                float cz1 = frontZ + cd;
                float cy0 = floorY;
                float cy1 = 1.0;
                float3 cutC = float3((cx0 + cx1) * 0.5, (cy0 + cy1) * 0.5, (cz0 + cz1) * 0.5);
                float3 cutH = float3((cx1 - cx0) * 0.5, (cy1 - cy0) * 0.5, (cz1 - cz0) * 0.5);
                float dCut = sdRoundBox(p - cutC, cutH, 0.0);

                // hall
                float dHall = sdRoundBox(p - float3(0, BASE_TOP + wh * 0.5, hcz), float3(hx, wh * 0.5, hz), 0.012);
                if (cutOn) dHall = max(dHall, -dCut);
                if (dHall < d) { d = dHall; id = 1.0; }

                // roof: slab + parapet
                {
                    float ox = hx + 0.02;
                    float oz = hz + 0.02;
                    float slab  = sdRoundBox(p - float3(0, eave + 0.012, hcz), float3(ox, 0.012, oz), 0.008);
                    float outer = sdRoundBox(p - float3(0, eave + 0.030, hcz), float3(ox, 0.030, oz), 0.008);
                    float inner = sdRoundBox(p - float3(0, eave + 0.040, hcz), float3(ox - 0.02, 0.040, oz - 0.02), 0.004);
                    float dRoof = min(slab, max(outer, -inner));
                    if (cutOn) dRoof = max(dRoof, -dCut);
                    if (dRoof < d) { d = dRoof; id = 2.0; }
                }

                // roof units
                if (_RoofUnits > 0.5)
                {
                    float ru = 100.0;
                    ru = min(ru, sdRoundBox(p - float3(hx * 0.50, eave + 0.056, hcz + hz * 0.30), float3(0.055, 0.028, 0.045), 0.008));
                    ru = min(ru, sdRoundBox(p - float3(hx * 0.10, eave + 0.050, hcz + hz * 0.30), float3(0.035, 0.022, 0.035), 0.008));
                    ru = min(ru, sdCylY(p - float3(hx * 0.75, eave + 0.056, hcz - hz * 0.25), 0.035, 0.020));
                    if (ru < d) { d = ru; id = 3.0; }
                }

                // ---------------- inside the cutaway ----------------
                float fx = -hx + cw * 0.5;
                float fy = floorY + 0.085;
                float fz = frontZ + cd * 0.5;
                float fl = max(cw * 0.36, 0.05);

                // furnace + supports
                float dF = sdCylX(p - float3(fx, fy, fz), 0.07, fl);
                if (dF < d) { d = dF; id = 5.0; }
                float sup = min(
                    sdRoundBox(p - float3(fx - fl * 0.6, floorY + 0.02, fz), float3(0.012, 0.02, 0.06), 0.005),
                    sdRoundBox(p - float3(fx + fl * 0.6, floorY + 0.02, fz), float3(0.012, 0.02, 0.06), 0.005));
                if (sup < d) { d = sup; id = 6.0; }

                // vertical pipe from the furnace up through the missing roof
                {
                    float y0 = fy + 0.06;
                    float y1 = eave + 0.05;
                    float dP = sdCylY(p - float3(fx + fl * 0.35, (y0 + y1) * 0.5, fz), 0.02, max((y1 - y0) * 0.5, 0.01));
                    if (dP < d) { d = dP; id = 9.0; }
                }

                // horizontal pipe along the inner back wall
                {
                    float py = floorY + (wh - 0.03) * 0.72;
                    float dP2 = sdCylX(p - float3(fx, py, frontZ + cd - 0.02), 0.012, cw * 0.45);
                    if (dP2 < d) { d = dP2; id = 9.0; }
                }

                // two tanks inside
                {
                    float t1 = sdCylY(p - float3(-hx + cw * 0.18, floorY + 0.07, frontZ + cd * 0.84), 0.035, 0.07);
                    float t2 = sdCylY(p - float3(-hx + cw * 0.82, floorY + 0.06, frontZ + cd * 0.84), 0.030, 0.06);
                    float dT = min(t1, t2);
                    if (dT < d) { d = dT; id = 7.0; }
                }

                // conveyor belt in front of the furnace
                {
                    float belt = sdRoundBox(p - float3(fx, floorY + 0.032, frontZ + 0.04), float3(cw * 0.45, 0.008, 0.03), 0.004);
                    float legs = min(
                        sdRoundBox(p - float3(fx - cw * 0.38, floorY + 0.014, frontZ + 0.04), float3(0.008, 0.014, 0.025), 0.003),
                        sdRoundBox(p - float3(fx + cw * 0.38, floorY + 0.014, frontZ + 0.04), float3(0.008, 0.014, 0.025), 0.003));
                    if (belt < d) { d = belt; id = 8.0; }
                    if (legs < d) { d = legs; id = 6.0; }
                }

                // ---------------- chimney + smoke ----------------
                if (_Chimney > 0.5)
                {
                    float cxm = hx - 0.08;
                    float czm = hcz + hz - 0.07;
                    float baseY = eave - 0.02;
                    float chimH = 0.16;
                    float3 q = p - float3(cxm, 0.0, czm);
                    float shaft = sdCylY(q - float3(0, baseY + chimH * 0.5, 0), 0.03, chimH * 0.5);
                    float ring  = sdCylY(q - float3(0, baseY + chimH, 0), 0.04, 0.012);
                    float dCh = min(shaft, ring);
                    if (dCh < d) { d = dCh; id = 4.0; }

                    if (_Smoke > 0.5)
                    {
                        float topY = baseY + chimH + 0.012;
                        float range = max(0.46 - topY, 0.03);
                        for (int j = 0; j < 2; j++)
                        {
                            float f = frac(tm * 0.25 + j * 0.5);
                            float3 c = float3(cxm + 0.015 * sin(f * 6.2831), topY + 0.02 + f * range, czm);
                            float r = 0.014 + 0.032 * sin(f * 3.14159);
                            float puff = length(p - c) - r;
                            if (puff < d) { d = puff; id = 10.0; }
                        }
                    }
                }

                // ---------------- storage tanks in the yard ----------------
                float nT = floor(_TankCount + 0.5);
                for (int i = 0; i < 4; i++)
                {
                    if (i < nT)
                    {
                        float fi = i;
                        float th = 0.12 + 0.05 * fmod(fi + 1.0, 3.0);
                        float tx = 0.08 + fi * 0.105;
                        float tz = frontZ - 0.09;
                        float tank = sdCylY(p - float3(tx, BASE_TOP + th * 0.5, tz), 0.05, th * 0.5);
                        float dome = sdEllipsoid(p - float3(tx, BASE_TOP + th, tz), float3(0.05, 0.03, 0.05));
                        float dT2 = min(tank, dome) * 0.9;
                        if (dT2 < d) { d = dT2; id = 7.0; }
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
                    bool frame = m > -0.010;
                    bool bar = abs(lp.x) < 0.005;
                    float3 g = _GlassColor.rgb;
                    if (abs((lp.x - lp.y) - hs.x * 0.5) < 0.007)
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
                float hx = _HallWidth * 0.5;
                float hz = _HallDepth * 0.5;
                float hcz = 0.43 - hz;
                float wh = _HallHeight;
                float eave = BASE_TOP + wh;
                float frontZ = hcz - hz;
                float floorY = BASE_TOP + 0.03;
                float cw = min(_CutWidth, 2.0 * hx - 0.12);
                float cd = min(_CutDepth, 2.0 * hz - 0.10);
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;
                float pulse = (_Animate > 0.5) ? (0.85 + 0.15 * sin(tm * 3.0)) : 1.0;
                float y = p.y;

                float fx = -hx + cw * 0.5;
                float fz = frontZ + cd * 0.5;
                float fl = max(cw * 0.36, 0.05);

                float3 col = _BaseColor.rgb;
                float glow = 0.0;

                // ---------------- ground plate ----------------
                if (Is(id, 0.0))
                {
                    col = _BaseColor.rgb;
                    if (n.y > 0.5)
                    {
                        bool inYard = abs(p.x) < 0.45 && p.z < frontZ + 0.03 && p.z > -0.46;
                        bool underHall = abs(p.x) < hx + 0.03 && p.z > frontZ - 0.03 && p.z < hcz + hz + 0.03;
                        if (inYard || underHall)
                        {
                            col = _YardColor.rgb;
                            float gx = abs(frac(p.x * 4.0) - 0.5);
                            float gz = abs(frac(p.z * 4.0) - 0.5);
                            if (gx > 0.485 || gz > 0.485) col *= 0.88;
                        }
                    }
                }
                // ---------------- hall (outside + inside the cutaway) ----------------
                else if (Is(id, 1.0))
                {
                    bool inCut = (_Cutaway > 0.5) && p.x < -hx + cw + 0.012 && p.z < frontZ + cd + 0.012 && y > floorY - 0.002;

                    if (inCut)
                    {
                        if (n.y > 0.5)
                        {
                            // inside floor with tile lines + furnace glow on it
                            col = _FloorColor.rgb;
                            float gx = abs(frac(p.x * 7.0) - 0.5);
                            float gz = abs(frac(p.z * 7.0) - 0.5);
                            if (gx > 0.47 || gz > 0.47) col *= 0.8;
                            float dist = length(float2(p.x - fx, p.z - fz));
                            col += _FurnaceColor.rgb * 0.30 * pulse * (1.0 - smoothstep(0.0, 0.16, dist));
                        }
                        else
                        {
                            // inside walls
                            col = _InnerWallColor.rgb;
                            float band = floor((y - floorY) / 0.07);
                            col *= lerp(0.92, 1.0, fmod(band, 2.0));
                        }
                    }
                    else
                    {
                        bool isFront = n.z < -0.7;
                        bool isSide = abs(n.x) > 0.7;
                        float yRel = (y - BASE_TOP) / wh;

                        col = (yRel < 0.52) ? _WallLowerColor.rgb : _WallUpperColor.rgb;
                        if (abs(yRel - 0.52) < 0.012) col = lerp(col, float3(1, 1, 1), 0.7);
                        if (y < BASE_TOP + 0.03) col = _PlinthColor.rgb;
                        if (y > eave - 0.02) col = _RoofTrimColor.rgb;

                        float N = floor(_WindowCount + 0.5);
                        float wy = BASE_TOP + wh * 0.35;
                        float2 whs = float2(0.04, min(0.05, wh * 0.15));

                        // front windows (on the intact part of the front wall)
                        float usable0 = ((_Cutaway > 0.5) ? (-hx + cw + 0.04) : (-hx + 0.04));
                        float usable1 = hx - 0.03;
                        float regionW = max(usable1 - usable0, 0.02);
                        if (isFront && N > 0.5)
                        {
                            float cellW = regionW / N;
                            float cell = clamp(floor((p.x - usable0) / cellW), 0.0, N - 1.0);
                            float cxw = usable0 + cellW * (cell + 0.5);
                            ApplyWindow(col, float2(p.x - cxw, y - wy), float2(min(cellW * 0.34, whs.x), whs.y));
                        }

                        // side windows
                        if (isSide && N > 0.5)
                        {
                            float s0 = frontZ + 0.05;
                            float s1 = hcz + hz - 0.05;
                            float cellW = (s1 - s0) / N;
                            float cell = clamp(floor((p.z - s0) / cellW), 0.0, N - 1.0);
                            float czw = s0 + cellW * (cell + 0.5);
                            ApplyWindow(col, float2(p.z - czw, y - wy), float2(min(cellW * 0.34, whs.x), whs.y));
                        }

                        // "AL" sign above the windows
                        if (isFront && _Sign > 0.5)
                        {
                            float sx = (usable0 + usable1) * 0.5;
                            float sy = eave - 0.065;
                            float2 sp = float2(p.x - sx, y - sy);
                            if (abs(sp.x) < 0.075 && abs(sp.y) < 0.036 && y > wy + whs.y + 0.012)
                            {
                                col = _SignColor.rgb;
                                float edge = min(0.075 - abs(sp.x), 0.036 - abs(sp.y));
                                if (edge < 0.005) col = lerp(col, float3(1, 1, 1), 0.7);

                                float sw = 0.0045;
                                // letter A
                                float2 a = sp - float2(-0.030, 0.0);
                                float dA = min(sdSeg2(a, float2(-0.018, -0.022), float2(0.0, 0.022)),
                                           min(sdSeg2(a, float2(0.0, 0.022), float2(0.018, -0.022)),
                                               sdSeg2(a, float2(-0.010, -0.008), float2(0.010, -0.008))));
                                // letter L
                                float2 l = sp - float2(0.032, 0.0);
                                float dL = min(sdSeg2(l, float2(-0.010, 0.022), float2(-0.010, -0.022)),
                                               sdSeg2(l, float2(-0.010, -0.022), float2(0.014, -0.022)));
                                if (min(dA, dL) < sw) col = _SignLetterColor.rgb;
                            }
                        }
                    }
                }
                // ---------------- roof ----------------
                else if (Is(id, 2.0))
                {
                    col = _RoofColor.rgb;
                    if (n.y < -0.5)
                    {
                        col *= 0.65;
                    }
                    else if (abs(n.y) < 0.5)
                    {
                        col = _RoofTrimColor.rgb;                        // parapet sides
                    }
                    else if (y > eave + 0.05)
                    {
                        col = _RoofTrimColor.rgb;                        // parapet top
                    }
                    else
                    {
                        float gx = abs(frac(p.x * 6.0) - 0.5);
                        float gz = abs(frac(p.z * 6.0) - 0.5);
                        if (gx > 0.48 || gz > 0.48) col *= 0.92;
                    }
                }
                // ---------------- roof units ----------------
                else if (Is(id, 3.0))
                {
                    col = _MetalColor.rgb * 1.08;
                    if (n.y > 0.7) col = lerp(col, float3(1, 1, 1), 0.3);
                }
                // ---------------- chimney ----------------
                else if (Is(id, 4.0))
                {
                    col = _ChimneyColor.rgb;
                    float topY = eave - 0.02 + 0.16;
                    if (y > topY - 0.055 && y < topY - 0.035) col = _RoofTrimColor.rgb;
                    if (n.y > 0.7) col *= 0.35;
                }
                // ---------------- furnace ----------------
                else if (Is(id, 5.0))
                {
                    col = _FurnaceColor.rgb;
                    float along = (p.x - fx) / (2.0 * fl) + 0.5;      // 0..1 along the furnace
                    float ring = abs(frac(along * 5.0) - 0.5);
                    if (ring > 0.43) col = _FurnaceRingColor.rgb;     // grey bands
                    glow = (ring > 0.43) ? 0.0 : 1.0;
                    if (abs(n.x) > 0.7)                               // glowing end caps
                    {
                        col = lerp(_FurnaceColor.rgb, float3(1.0, 0.85, 0.35), 0.6);
                        glow = 1.6;
                    }
                }
                // ---------------- metal supports ----------------
                else if (Is(id, 6.0))
                {
                    col = _MetalColor.rgb * 0.85;
                }
                // ---------------- tanks ----------------
                else if (Is(id, 7.0))
                {
                    col = _TankColor.rgb;
                    if (frac((y - BASE_TOP) * 12.0) < 0.07) col *= 0.78;
                    if (n.y > 0.7) col = lerp(col, float3(1, 1, 1), 0.25);
                }
                // ---------------- conveyor ----------------
                else if (Is(id, 8.0))
                {
                    col = _ConveyorColor.rgb;
                    if (n.y > 0.5)
                    {
                        float stripe = step(0.5, frac(p.x * 14.0 - tm * 0.8));
                        col = lerp(_ConveyorColor.rgb, _ConveyorColor.rgb * 1.6, stripe);
                    }
                }
                // ---------------- pipes ----------------
                else if (Is(id, 9.0))
                {
                    col = _PipeColor.rgb;
                    if (frac((p.x + y) * 9.0) < 0.07) col *= 0.75;
                }
                // ---------------- smoke ----------------
                else
                {
                    col = _SmokeColor.rgb;
                }

                // ---------------- soft toon lighting ----------------
                float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                float shadow = 1.0;
                if (_SoftShadows > 0.5 && !Is(id, 10.0))
                    shadow = SoftShadow(p + n * 0.004, Lo);
                float ao = Is(id, 10.0) ? 1.0 : CalcAO(p, n);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;
                if (Is(id, 10.0)) lit = lerp(0.6, 1.0, lit);

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.6, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + V))), 48.0) * _Gloss * lit;
                float specMask = (Is(id, 1.0) || Is(id, 10.0)) ? 0.25 : 1.0;
                col += spec * specMask;

                // furnace glows regardless of the light
                col += _FurnaceColor.rgb * glow * 0.35 * pulse;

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