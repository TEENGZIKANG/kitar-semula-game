// Toon Paper Recycling Factory - same style as ToonHouse (soft toon shading, tinted shadows,
// AO, soft ray-marched shadow, depth write). Built-in RP and URP.
// Put on a standard Unity Cube (scale 1,1,1). The FRONT (doors, sign, yard) is the -Z face,
// like the door of ToonHouse. Rotate the cube to turn the factory.
// Everything is adjustable from the material: size, roof style, doors, windows, chimneys,
// smoke, office annex, tank, bale pile, sign and all colours.
Shader "Custom/ToonFactory"
{
    Properties
    {
        [Header(Building Colors)]
        _WallColor     ("Wall",            Color) = (0.86, 0.88, 0.90, 1)
        _TrimColor     ("Trim / frames",   Color) = (0.33, 0.62, 0.45, 1)
        _PlinthColor   ("Plinth",          Color) = (0.55, 0.58, 0.64, 1)
        _RoofColor     ("Roof",            Color) = (0.90, 0.45, 0.35, 1)
        _RoofEdgeColor ("Roof gradient colour", Color) = (1.00, 0.68, 0.30, 1)
        _RoofGradient  ("Roof gradient amount", Range(0, 1)) = 0.35
        _GlassColor    ("Glass",           Color) = (0.65, 0.80, 0.90, 1)
        _DoorColor     ("Roller doors",    Color) = (0.95, 0.72, 0.22, 1)
        _AnnexColor    ("Office annex",    Color) = (0.98, 0.86, 0.72, 1)

        [Header(Industrial Colors)]
        _ChimneyColor  ("Chimney",         Color) = (0.78, 0.38, 0.30, 1)
        _TankColor     ("Pulp tank",       Color) = (0.62, 0.74, 0.82, 1)
        _PipeColor     ("Pipe",            Color) = (0.55, 0.58, 0.64, 1)
        _BaleColor     ("Paper bales",     Color) = (0.80, 0.64, 0.42, 1)
        _SmokeColor    ("Steam / smoke",   Color) = (0.97, 0.97, 1.00, 1)
        _SignColor     ("Sign plate",      Color) = (0.30, 0.66, 0.40, 1)
        _SignIconColor ("Sign symbol",     Color) = (0.97, 0.97, 0.92, 1)
        _BaseColor     ("Ground plate",    Color) = (0.60, 0.74, 0.50, 1)
        _YardColor     ("Concrete yard",   Color) = (0.74, 0.75, 0.78, 1)

        [Header(Size and Roof)]
        _HallWidth   ("Hall width",  Range(0.4, 0.9))   = 0.72
        _HallDepth   ("Hall depth",  Range(0.3, 0.75))  = 0.56
        _HallHeight  ("Hall height", Range(0.15, 0.4))  = 0.24
        [IntRange] _RoofStyle  ("Roof: 0 flat, 1 sawtooth, 2 gable", Range(0, 2)) = 1
        [IntRange] _TeethCount ("Sawtooth count", Range(2, 5)) = 3
        _RoofHeight  ("Roof height", Range(0.03, 0.18)) = 0.09

        [Header(Doors Windows Details)]
        [IntRange] _DoorCount   ("Roller doors", Range(1, 3)) = 2
        [IntRange] _WindowCount ("Windows per side wall", Range(0, 6)) = 3
        [Toggle] _Corrugated ("Corrugated wall ribs", Float) = 1
        [Toggle] _Sign       ("Recycle sign", Float) = 1
        [Toggle] _Annex      ("Office annex", Float) = 1

        [Header(Chimneys and Yard)]
        [IntRange] _Chimneys ("Chimneys", Range(0, 3)) = 2
        _ChimneyHeight ("Chimney height", Range(0.04, 0.25)) = 0.16
        [Toggle] _Smoke ("Animated smoke", Float) = 1
        _SmokeSpeed ("Smoke speed", Range(0, 1)) = 0.25
        [Toggle] _Tank ("Pulp tank + pipe", Float) = 1
        _TankHeight ("Tank height", Range(0.1, 0.4)) = 0.26
        [IntRange] _Bales ("Paper bales in yard", Range(0, 6)) = 6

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

            float4 _WallColor, _TrimColor, _PlinthColor, _RoofColor, _RoofEdgeColor;
            float  _RoofGradient;
            float4 _GlassColor, _DoorColor, _AnnexColor;
            float4 _ChimneyColor, _TankColor, _PipeColor, _BaleColor, _SmokeColor;
            float4 _SignColor, _SignIconColor, _BaseColor, _YardColor;
            float  _HallWidth, _HallDepth, _HallHeight, _RoofStyle, _TeethCount, _RoofHeight;
            float  _DoorCount, _WindowCount, _Corrugated, _Sign, _Annex;
            float  _Chimneys, _ChimneyHeight, _Smoke, _SmokeSpeed, _Tank, _TankHeight, _Bales;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;

            static const float BASE_TOP = -0.42;   // top of the ground plate
            static const float BALE_X = -0.02;     // centre of the bale pile
            static const float BALE_Z = -0.34;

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

            // Material ids: 0 ground, 1 hall walls, 2 roof, 3 annex, 4 chimney,
            //               5 tank, 6 pipe, 7 bale, 8 smoke
            float2 Map(float3 p)
            {
                float hx = _HallWidth * 0.5;
                float hz = _HallDepth * 0.5;
                float hcz = 0.43 - hz;                 // hall is pushed to the back of the plate
                float wh = _HallHeight;
                float eave = BASE_TOP + wh;
                float frontZ = hcz - hz;

                // ground plate
                float d = sdRoundBox(p - float3(0, -0.46, 0), float3(0.49, 0.04, 0.49), 0.02);
                float id = 0.0;

                // main hall
                float dHall = sdRoundBox(p - float3(0, BASE_TOP + wh * 0.5, hcz),
                                         float3(hx, wh * 0.5, hz), 0.012);
                if (dHall < d) { d = dHall; id = 1.0; }

                // ---------------- roof ----------------
                float dRoof = 100.0;
                float style = floor(_RoofStyle + 0.5);

                if (style < 0.5)
                {
                    // flat roof with a parapet
                    float ox = hx + 0.02;
                    float oz = hz + 0.02;
                    float slab  = sdRoundBox(p - float3(0, eave + 0.012, hcz), float3(ox, 0.012, oz), 0.008);
                    float outer = sdRoundBox(p - float3(0, eave + 0.030, hcz), float3(ox, 0.030, oz), 0.008);
                    float inner = sdRoundBox(p - float3(0, eave + 0.040, hcz), float3(ox - 0.02, 0.040, oz - 0.02), 0.004);
                    dRoof = min(slab, max(outer, -inner));
                }
                else if (style < 1.5)
                {
                    // sawtooth roof: vertical glass faces towards the front (-Z)
                    float ox = hx + 0.015;
                    float oz = hz + 0.012;
                    float slab = sdRoundBox(p - float3(0, eave + 0.008, hcz), float3(ox, 0.008, oz), 0.006);

                    float n = floor(_TeethCount + 0.5);
                    float P = (2.0 * hz) / n;
                    float H = _RoofHeight;
                    float yBase = eave + 0.016;
                    float k = clamp(floor((p.z - frontZ) / P), 0.0, n - 1.0);
                    float teeth = 100.0;

                    [unroll]
                    for (int j = -1; j <= 1; j++)
                    {
                        float kk = clamp(k + j, 0.0, n - 1.0);
                        float u = p.z - (frontZ + kk * P);
                        float yy = p.y - yBase;
                        float dd = (H * u + P * yy - H * P) / sqrt(H * H + P * P);
                        float tri = max(max(-u, -yy), dd);
                        tri = max(tri, abs(p.x) - ox);
                        teeth = min(teeth, tri);
                    }
                    dRoof = min(slab, teeth * 0.9);
                }
                else
                {
                    // gable roof, ridge along X
                    float rdz = hz + 0.03;
                    float ox = hx + 0.03;
                    float rise = _RoofHeight;
                    float apexY = eave + rise;
                    float zl = abs(p.z - hcz);
                    float len = sqrt(rise * rise + rdz * rdz);
                    float dPl = (zl * rise + (p.y - apexY) * rdz) / len;
                    dRoof = max(max(dPl, -(p.y - (eave - 0.01))), abs(p.x) - ox) * 0.9;
                }
                if (dRoof < d) { d = dRoof; id = 2.0; }

                // ---------------- office annex ----------------
                if (_Annex > 0.5)
                {
                    float ax = -hx + 0.10;
                    float az = frontZ + 0.02;
                    float dA = sdRoundBox(p - float3(ax, BASE_TOP + 0.075, az), float3(0.10, 0.075, 0.10), 0.01);
                    if (dA < d) { d = dA; id = 3.0; }
                    float dAR = sdRoundBox(p - float3(ax, BASE_TOP + 0.158, az), float3(0.115, 0.012, 0.115), 0.008);
                    if (dAR < d) { d = dAR; id = 2.0; }
                }

                // ---------------- chimneys (+ smoke) ----------------
                float nCh = floor(_Chimneys + 0.5);
                float ch = _ChimneyHeight;
                float baseY = eave - 0.02;
                float chz = hcz + hz - 0.07;

                for (int i = 0; i < 3; i++)
                {
                    if (i < nCh)
                    {
                        float cx = hx - 0.08 - i * 0.10;
                        float3 q = p - float3(cx, 0.0, chz);
                        float shaft = sdCylY(q - float3(0, baseY + ch * 0.5, 0), 0.032, ch * 0.5);
                        float ring  = sdCylY(q - float3(0, baseY + ch, 0), 0.042, 0.012);
                        float dCh = min(shaft, ring);
                        if (dCh < d) { d = dCh; id = 4.0; }

                        if (_Smoke > 0.5)
                        {
                            float topY = baseY + ch + 0.012;
                            float range = max(0.46 - topY, 0.03);
                            for (int j = 0; j < 2; j++)
                            {
                                float f = frac(_Time.y * _SmokeSpeed + i * 0.37 + j * 0.5);
                                float3 c = float3(cx + 0.015 * sin(f * 6.2831 + i), topY + 0.02 + f * range, chz);
                                float r = 0.014 + 0.032 * sin(f * 3.14159);
                                float puff = length(p - c) - r;
                                if (puff < d) { d = puff; id = 8.0; }
                            }
                        }
                    }
                }

                // ---------------- pulp tank + pipe ----------------
                if (_Tank > 0.5)
                {
                    float tx = hx - 0.05;
                    float tz = -0.36;
                    float th = _TankHeight;
                    float tank = sdCylY(p - float3(tx, BASE_TOP + th * 0.5, tz), 0.075, th * 0.5);
                    float dome = sdEllipsoid(p - float3(tx, BASE_TOP + th, tz), float3(0.075, 0.04, 0.075));
                    float dT = min(tank, dome) * 0.9;
                    if (dT < d) { d = dT; id = 5.0; }

                    float z0 = tz;
                    float z1 = max(frontZ + 0.02, tz + 0.03);
                    float dP = sdCylZ(p - float3(tx, BASE_TOP + 0.09, (z0 + z1) * 0.5), 0.016, (z1 - z0) * 0.5);
                    if (dP < d) { d = dP; id = 6.0; }
                }

                // ---------------- paper bale pile ----------------
                float nB = floor(_Bales + 0.5);
                for (int b = 0; b < 6; b++)
                {
                    if (b < nB)
                    {
                        float fb = b;
                        float row = (fb < 2.5) ? 0.0 : ((fb < 4.5) ? 1.0 : 2.0);
                        float colI = (fb < 2.5) ? fb : ((fb < 4.5) ? fb - 3.0 : 0.0);
                        float bx = BALE_X;
                        if (row < 0.5) bx = BALE_X + (colI - 1.0) * 0.085;
                        else if (row < 1.5) bx = BALE_X + (colI - 0.5) * 0.085;
                        float by = BASE_TOP + 0.025 + row * 0.05;
                        float dB = sdRoundBox(p - float3(bx, by, BALE_Z), float3(0.04, 0.025, 0.03), 0.006);
                        if (dB < d) { d = dB; id = 7.0; }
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
                    col = (frame || bar) ? _TrimColor.rgb : g;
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
                // Ray starts on the cube surface and travels away from the camera
                float3 ro = i.objPos;
                float3 camObj = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                float3 rd = normalize(ro - camObj);
                if (unity_OrthoParams.w > 0.5)
                {
                    float3 fwdWorld = -UNITY_MATRIX_V[2].xyz;
                    rd = normalize(mul((float3x3)unity_WorldToObject, fwdWorld));
                }

                // Sphere tracing inside the cube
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
                float y = p.y;

                float3 col = _BaseColor.rgb;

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
                // ---------------- hall walls ----------------
                else if (Is(id, 1.0))
                {
                    col = _WallColor.rgb;
                    bool isFront = n.z < -0.7;
                    bool isBack = n.z > 0.7;
                    bool isSide = abs(n.x) > 0.7;
                    float u = isSide ? p.z : p.x;

                    if (_Corrugated > 0.5 && (isFront || isBack || isSide))
                        col *= lerp(0.93, 1.0, step(0.5, frac(u * 38.0)));

                    if (y < BASE_TOP + 0.035) col = _PlinthColor.rgb;
                    if (y > eave - 0.024) col = _TrimColor.rgb;

                    // windows on the side and back walls
                    float N = floor(_WindowCount + 0.5);
                    if ((isBack || isSide) && N > 0.5)
                    {
                        float faceHalf = isSide ? hz : hx;
                        float centerU = isSide ? hcz : 0.0;
                        float uu = u - centerU;
                        float cellW = (faceHalf * 2.0) / N;
                        float cell = clamp(floor((uu + faceHalf) / cellW), 0.0, N - 1.0);
                        float cx = -faceHalf + cellW * (cell + 0.5);
                        float cy = BASE_TOP + wh * 0.62;
                        float2 hs = float2(min(cellW * 0.32, 0.05), min(0.028, wh * 0.14));
                        ApplyWindow(col, float2(uu - cx, y - cy), hs);
                    }

                    // front wall: roller doors + recycle sign
                    if (isFront)
                    {
                        float usable0 = (_Annex > 0.5) ? (-hx + 0.22) : (-hx + 0.03);
                        float usable1 = hx - 0.03;
                        float regionW = max(usable1 - usable0, 0.02);
                        float D = floor(_DoorCount + 0.5);
                        float cellW = regionW / D;
                        float cell = clamp(floor((p.x - usable0) / cellW), 0.0, D - 1.0);
                        float cx = usable0 + cellW * (cell + 0.5);
                        float dw = min(0.085, cellW * 0.38);
                        float dh = min(0.16, wh * 0.72);
                        float2 dp = float2(p.x - cx, y - BASE_TOP);

                        if (abs(dp.x) < dw && dp.y < dh)
                        {
                            float edge = min(dw - abs(dp.x), dh - dp.y);
                            float slat = step(0.5, frac(dp.y * 34.0));
                            col = lerp(_DoorColor.rgb * 0.82, _DoorColor.rgb, slat);
                            if (edge < 0.012) col = _TrimColor.rgb;
                        }

                        if (_Sign > 0.5)
                        {
                            float sx = (usable0 + usable1) * 0.5;
                            float sTop = eave - 0.03;
                            float sBot = BASE_TOP + dh + 0.02;
                            float sh = (sTop - sBot) * 0.5;
                            if (sh > 0.014)
                            {
                                float sy = (sTop + sBot) * 0.5;
                                float shh = min(sh, 0.04);
                                float sw = min(0.15, regionW * 0.42);
                                float2 sp = float2(p.x - sx, y - sy);
                                if (abs(sp.x) < sw && abs(sp.y) < shh)
                                {
                                    col = _SignColor.rgb;
                                    float edge = min(sw - abs(sp.x), shh - abs(sp.y));
                                    if (edge < 0.006) col = lerp(col, float3(1, 1, 1), 0.6);

                                    // recycle symbol: ring with three gaps
                                    float R = shh * 0.62;
                                    float2 rv = sp - float2(-sw + shh * 1.25, 0.0);
                                    float rr = length(rv);
                                    float seg = frac(atan2(rv.y, rv.x) * 0.477465);
                                    if (abs(rr - R) < shh * 0.14 && seg < 0.8) col = _SignIconColor.rgb;

                                    // stylised text bars
                                    if (sp.x > -sw + shh * 2.4 && sp.x < sw - shh * 0.5)
                                    {
                                        if (abs(sp.y - shh * 0.32) < shh * 0.14 || abs(sp.y + shh * 0.32) < shh * 0.14)
                                            col = _SignIconColor.rgb;
                                    }
                                }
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
                    else
                    {
                        float g = 1.0 - saturate((y - eave) / max(_RoofHeight + 0.02, 0.04));
                        col = lerp(col, _RoofEdgeColor.rgb, g * _RoofGradient);
                    }

                    // sawtooth glass faces
                    if (_RoofStyle > 0.5 && _RoofStyle < 1.5 && n.z < -0.7 && y > eave + 0.02 && abs(p.x) < hx + 0.005)
                    {
                        col = _GlassColor.rgb;
                        float panes = max(floor((hx * 2.0) / 0.09 + 0.5), 1.0);
                        float uP = frac((p.x + hx) / (hx * 2.0) * panes);
                        if (abs(uP - 0.5) > 0.465) col = _TrimColor.rgb;
                        float yy = y - (eave + 0.016);
                        if (yy < 0.008) col = _TrimColor.rgb;
                        if (abs((p.x * 0.7 - yy) - 0.05) < 0.006) col = lerp(col, float3(1, 1, 1), 0.5);
                    }
                }
                // ---------------- office annex ----------------
                else if (Is(id, 3.0))
                {
                    col = _AnnexColor.rgb;
                    float ax = -hx + 0.10;
                    float az = frontZ + 0.02;
                    if (y < BASE_TOP + 0.02) col = _PlinthColor.rgb;

                    if (n.z < -0.7)
                    {
                        // door
                        float2 dp = float2(p.x - (ax + 0.045), y - BASE_TOP);
                        if (abs(dp.x) < 0.025 && dp.y < 0.10)
                        {
                            float edge = min(0.025 - abs(dp.x), 0.10 - dp.y);
                            col = (edge < 0.007) ? _TrimColor.rgb : _DoorColor.rgb;
                            if (length(dp - float2(0.015, 0.045)) < 0.006) col = float3(1.0, 0.85, 0.35);
                        }
                        ApplyWindow(col, float2(p.x - (ax - 0.045), y - (BASE_TOP + 0.085)), float2(0.03, 0.025));
                    }
                    else if (abs(n.x) > 0.7)
                    {
                        ApplyWindow(col, float2(p.z - az, y - (BASE_TOP + 0.085)), float2(0.03, 0.025));
                    }
                }
                // ---------------- chimney ----------------
                else if (Is(id, 4.0))
                {
                    col = _ChimneyColor.rgb;
                    float topY = eave - 0.02 + _ChimneyHeight;
                    if (y > topY - 0.055 && y < topY - 0.035) col = float3(0.97, 0.97, 0.95);
                    if (y > topY - 0.005) col = _ChimneyColor.rgb * 0.85;
                    if (n.y > 0.7) col *= 0.35;
                }
                // ---------------- tank ----------------
                else if (Is(id, 5.0))
                {
                    col = _TankColor.rgb;
                    if (frac((y - BASE_TOP) * 14.0) < 0.07) col *= 0.78;
                    if (n.y > 0.7) col = lerp(col, float3(1, 1, 1), 0.25);
                }
                // ---------------- pipe ----------------
                else if (Is(id, 6.0))
                {
                    col = _PipeColor.rgb;
                }
                // ---------------- bales ----------------
                else if (Is(id, 7.0))
                {
                    col = _BaleColor.rgb;
                    if (n.y > 0.7) col = lerp(col, float3(1, 1, 1), 0.35);

                    float row = floor((y - BASE_TOP) / 0.05);
                    float kx = floor((p.x - (BALE_X - 0.085)) / 0.0425 + 0.5);
                    float centerX = (BALE_X - 0.085) + kx * 0.0425;
                    bool parityOk = abs(fmod(kx, 2.0) - fmod(row, 2.0)) < 0.5;
                    if (parityOk && abs(p.x - centerX) < 0.005) col = _BaleColor.rgb * 0.55;
                }
                // ---------------- smoke ----------------
                else
                {
                    col = _SmokeColor.rgb;
                }

                // ---------------- soft toon lighting ----------------
                float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                float shadow = 1.0;
                if (_SoftShadows > 0.5 && !Is(id, 8.0))
                    shadow = SoftShadow(p + n * 0.004, Lo);
                float ao = Is(id, 8.0) ? 1.0 : CalcAO(p, n);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;
                if (Is(id, 8.0)) lit = lerp(0.6, 1.0, lit);

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.6, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + V))), 48.0) * _Gloss * lit;
                float specMask = (Is(id, 1.0) || Is(id, 7.0) || Is(id, 8.0)) ? 0.25 : 1.0;
                col += spec * specMask;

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