// Toon Money - a banded bundle of banknotes for game currency (companion to the other toon shaders).
// Built-in RP and URP. Made for a Cube with scale (1, 0.4, 0.5), but it reads the object's real scale
// and raymarches in true proportions, so it never stretches and adapts to other bundle sizes
// (keep roughly a 2:1 footprint, length along X, thickness along Y).
//   * stack of staggered sheets: toon edge layers on the four sides
//   * printed banknote on the top face: border, guilloche pattern, portrait oval, big denomination
//     (any value 1..999 drawn with 7-segment digits), corner numerals, seal, serial bars,
//     and a rainbow security thread; plain emblem back on the bottom face
//   * paper band wrapped around the middle, printed with the denomination
//   * optional shine sweep, foil shimmer and sparkles for that "game currency" pop
// FRONT = -Z. The top note reads correctly when viewed from the front (x right, +z up).
Shader "Custom/ToonMoney"
{
    Properties
    {
        [Header(Note)]
        _NoteColor   ("Note green",       Color) = (0.38, 0.68, 0.40, 1)
        _NoteDark    ("Note dark green",  Color) = (0.20, 0.45, 0.28, 1)
        _InkColor    ("Ink",              Color) = (0.12, 0.30, 0.20, 1)
        _NumberColor ("Denomination color", Color) = (0.95, 0.98, 0.82, 1)
        _GoldColor   ("Gold (seal / foil)", Color) = (1.00, 0.82, 0.30, 1)
        _PaperEdge   ("Paper edge",       Color) = (0.93, 0.95, 0.86, 1)
        [IntRange] _Value ("Denomination", Range(1, 999)) = 100

        [Header(Band)]
        [Toggle] _Band ("Paper band", Float) = 1
        _BandColor ("Band color", Color) = (0.97, 0.86, 0.45, 1)
        _BandInk   ("Band print", Color) = (0.15, 0.40, 0.28, 1)
        _BandWidth ("Band width (fraction of half length)", Range(0.08, 0.4)) = 0.18

        [Header(Stack)]
        _Sheets  ("Visible sheets", Range(10, 120)) = 48
        _Stagger ("Sheet stagger", Range(0, 1)) = 0.5

        [Header(Foil and Shine)]
        [Toggle] _Foil    ("Rainbow security thread", Float) = 1
        [Toggle] _Shine   ("Shine sweep", Float) = 1
        _ShineSpeed ("Shine speed", Range(0.1, 2)) = 0.6
        [Toggle] _Sparkle ("Sparkles", Float) = 1
        [Toggle] _Animate ("Animate", Float) = 1
        _AnimSpeed ("Animation speed", Range(0, 3)) = 1

        [Header(Soft Toon Shading)]
        _LightYaw   ("Light yaw (degrees)",   Range(0, 360)) = 127
        _LightPitch ("Light pitch (degrees)", Range(5, 90))  = 58
        _ShadowColor ("Shadow tint", Color) = (0.58, 0.62, 0.86, 1)
        _ShadowThreshold ("Shadow threshold", Range(0, 1)) = 0.45
        _ShadowSoftness ("Shadow softness", Range(0.001, 0.5)) = 0.25
        _Gloss ("Gloss", Range(0, 1)) = 0.3
        [Toggle] _SoftShadows ("Cast soft shadows (band on notes)", Float) = 1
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

            float4 _NoteColor, _NoteDark, _InkColor, _NumberColor, _GoldColor, _PaperEdge;
            float  _Value;
            float  _Band, _BandWidth;
            float4 _BandColor, _BandInk;
            float  _Sheets, _Stagger;
            float  _Foil, _Shine, _ShineSpeed, _Sparkle, _Animate, _AnimSpeed;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;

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
            float hash11(float x)
            {
                return frac(sin(x * 127.1) * 43758.5453);
            }

            float hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float sdBox2(float2 p, float2 b)
            {
                float2 q = abs(p) - b;
                return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
            }

            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            float3 ObjScale()
            {
                return float3(
                    length(float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20)),
                    length(float3(unity_ObjectToWorld._m01, unity_ObjectToWorld._m11, unity_ObjectToWorld._m21)),
                    length(float3(unity_ObjectToWorld._m02, unity_ObjectToWorld._m12, unity_ObjectToWorld._m22)));
            }

            // ---------------- seven-segment digits ----------------
            float SegCode(float d)
            {
                d = floor(d + 0.5);
                if (d < 0.5) return 63.0;
                if (d < 1.5) return 6.0;
                if (d < 2.5) return 91.0;
                if (d < 3.5) return 79.0;
                if (d < 4.5) return 102.0;
                if (d < 5.5) return 109.0;
                if (d < 6.5) return 125.0;
                if (d < 7.5) return 7.0;
                if (d < 8.5) return 127.0;
                return 111.0;
            }

            float SegBit(float code, float k)
            {
                return fmod(floor(code / exp2(k)), 2.0);
            }

            // digit local space: x in [-0.25, 0.25], y in [-0.5, 0.5]
            float DigitMask(float2 p, float d)
            {
                float code = SegCode(d);
                float m = 0.0;
                if (SegBit(code, 0.0) > 0.5 && sdBox2(p - float2(0.0, 0.44), float2(0.17, 0.045)) < 0.0) m = 1.0;     // a
                if (SegBit(code, 1.0) > 0.5 && sdBox2(p - float2(0.21, 0.22), float2(0.045, 0.19)) < 0.0) m = 1.0;    // b
                if (SegBit(code, 2.0) > 0.5 && sdBox2(p - float2(0.21, -0.22), float2(0.045, 0.19)) < 0.0) m = 1.0;   // c
                if (SegBit(code, 3.0) > 0.5 && sdBox2(p - float2(0.0, -0.44), float2(0.17, 0.045)) < 0.0) m = 1.0;    // d
                if (SegBit(code, 4.0) > 0.5 && sdBox2(p - float2(-0.21, -0.22), float2(0.045, 0.19)) < 0.0) m = 1.0;  // e
                if (SegBit(code, 5.0) > 0.5 && sdBox2(p - float2(-0.21, 0.22), float2(0.045, 0.19)) < 0.0) m = 1.0;   // f
                if (SegBit(code, 6.0) > 0.5 && sdBox2(p - float2(0.0, 0.0), float2(0.17, 0.045)) < 0.0) m = 1.0;      // g
                return m;
            }

            // Up to three digits centred on p = 0. size = digit height, spacing = digit pitch.
            float NumberMask(float2 p, float value, float size, float spacing)
            {
                float v = clamp(floor(value + 0.5), 0.0, 999.0);
                float n = (v >= 100.0) ? 3.0 : ((v >= 10.0) ? 2.0 : 1.0);
                float m = 0.0;
                [unroll]
                for (int i = 0; i < 3; i++)
                {
                    if (i < n)
                    {
                        float cx = ((i + 0.5) - n * 0.5) * spacing;
                        float dgt = fmod(floor(v / pow(10.0, n - 1.0 - i)), 10.0);
                        float2 lp = (p - float2(cx, 0.0)) / size;
                        m = max(m, DigitMask(lp, dgt));
                    }
                }
                return m;
            }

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

            float3 Rainbow(float h)
            {
                return 0.5 + 0.5 * cos(6.2831853 * (h + float3(0.0, 0.33, 0.67)));
            }

            // ---------------- scene ----------------
            // Distances are in real (scaled) units. H = half extents of the cube.
            float2 Map(float3 p, float3 H)
            {
                float sT = min(H.y, H.z) * 0.05;                       // how far the band stands proud
                float3 bh = float3(H.x - 0.004, H.y - sT, H.z - sT - 0.004);

                // staggered sheets
                float lc = floor((p.y + bh.y) / (2.0 * bh.y) * _Sheets);
                float hx = hash11(lc) - 0.5;
                float hz = hash11(lc + 31.7) - 0.5;
                float3 off = float3(hx, 0.0, hz) * 0.006 * _Stagger;
                float rr = min(0.01, 0.4 * min(bh.y, bh.z));

                float d = sdRoundBox(p - off, bh, rr);
                float id = 0.0;

                if (_Band > 0.5)
                {
                    float sw = _BandWidth * H.x;
                    float dS = sdRoundBox(p, float3(sw, H.y, H.z), 0.004);
                    if (dS < d) { d = dS; id = 1.0; }
                }
                return float2(d, id);
            }

            float3 CalcNormal(float3 p, float3 H)
            {
                float2 e = float2(1.0, -1.0) * 0.0006;
                return normalize(
                    e.xyy * Map(p + e.xyy, H).x +
                    e.yyx * Map(p + e.yyx, H).x +
                    e.yxy * Map(p + e.yxy, H).x +
                    e.xxx * Map(p + e.xxx, H).x);
            }

            float CalcAO(float3 p, float3 n, float3 H)
            {
                float occ = 0.0;
                float sca = 1.0;
                [unroll]
                for (int i = 0; i < 4; i++)
                {
                    float h = 0.004 + 0.012 * i;
                    float d = Map(p + n * h, H).x;
                    occ += (h - d) * sca;
                    sca *= 0.8;
                }
                return saturate(1.0 - 6.0 * occ);
            }

            float SoftShadow(float3 ro, float3 rd, float3 H)
            {
                float res = 1.0;
                float t = 0.004;
                float tmax = 2.0 * length(H);
                [loop]
                for (int i = 0; i < 24; i++)
                {
                    float h = Map(ro + rd * t, H).x;
                    res = min(res, 10.0 * h / t);
                    t += clamp(h, 0.004, 0.06);
                    if (res < 0.001 || t > tmax) break;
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

            // ---------------- printed artwork ----------------
            // q: x in [-asp, asp], y in [-1, 1] (units of the note's half depth), +y = back (up when viewed from the front)
            float3 NoteBase(float2 q, float asp, float3 baseCol)
            {
                float3 col = baseCol;
                float g1 = sin(length(q - float2(-1.05, 0.0)) * 55.0) * 0.5 + 0.5;
                float g2 = sin(length(q - float2(1.1, 0.0)) * 48.0) * 0.5 + 0.5;
                col = lerp(col, _NoteDark.rgb, 0.18 * smoothstep(0.35, 0.65, g1) + 0.12 * smoothstep(0.4, 0.6, g2));
                col = lerp(col, _NoteDark.rgb, 0.12 * step(0.9, frac(q.y * 9.0 + sin(q.x * 5.0) * 0.4)));

                float2 ad = float2(asp, 1.0) - abs(q);
                float bm = min(ad.x, ad.y);
                if (bm < 0.05) col = _NoteDark.rgb;
                else if (bm < 0.065) col = _PaperEdge.rgb;
                return col;
            }

            float3 NoteFront(float2 q, float asp, float tm, float3 Vw, float foilOn)
            {
                float3 col = NoteBase(q, asp, _NoteColor.rgb);
                float2 ad = float2(asp, 1.0) - abs(q);
                float bm = min(ad.x, ad.y);

                // portrait oval with a bust
                float2 pq = q - float2(-1.05, 0.0);
                float oval = length(pq / float2(0.55, 0.72));
                if (oval < 1.0)
                {
                    col = lerp(_NoteDark.rgb, _PaperEdge.rgb, 0.65);
                    float head = length((pq - float2(0.0, 0.17)) / float2(0.2, 0.24));
                    float body = length((pq - float2(0.0, -0.5)) / float2(0.42, 0.38));
                    if (head < 1.0 || body < 1.0) col = _InkColor.rgb;
                }
                if (oval > 0.93 && oval < 1.0) col = _InkColor.rgb;
                if (oval >= 1.0 && oval < 1.06) col = _GoldColor.rgb;

                // security thread with a rainbow shimmer
                if (abs(q.x - 0.44) < 0.03 && bm > 0.07)
                {
                    float dash = step(0.3, frac(q.y * 8.0));
                    float3 foil = lerp(_GoldColor.rgb, Rainbow(Vw.x * 0.8 + q.y * 0.3 + tm * 0.25), 0.7 * foilOn);
                    col = lerp(_NoteDark.rgb, foil, dash);
                }

                // big denomination with a drop shadow
                float2 nq = q - float2(1.12, 0.0);
                float nm = NumberMask(nq, _Value, 0.62, 0.40);
                float ns = NumberMask(nq - float2(0.025, -0.03), _Value, 0.62, 0.40);
                col = lerp(col, _InkColor.rgb, ns * 0.9);
                col = lerp(col, _NumberColor.rgb, nm);

                // corner numerals
                float cm = NumberMask(q - float2(-1.65, 0.70), _Value, 0.2, 0.14);
                cm = max(cm, NumberMask(q - float2(-1.65, -0.70), _Value, 0.2, 0.14));
                cm = max(cm, NumberMask(q - float2(1.65, -0.70), _Value, 0.2, 0.14));
                col = lerp(col, _InkColor.rgb, cm);

                // seal (top right) with radial ticks
                float2 sq = q - float2(1.62, 0.62);
                float sr = length(sq);
                float sa = atan2(sq.y, sq.x);
                if (sr < 0.20 && sr > 0.16) col = _GoldColor.rgb;
                if (sr < 0.12 && sr > 0.02 && step(0.5, frac(sa * 1.9099)) > 0.5) col = _GoldColor.rgb;
                if (sr < 0.04) col = _GoldColor.rgb;

                // serial bars
                float sm = TextRow(q - float2(0.62, -0.62), 7.0, 0.09, 0.04, 4.0);
                col = lerp(col, _InkColor.rgb, sm);

                return col;
            }

            float3 NoteBack(float2 q, float asp)
            {
                float3 col = NoteBase(q, asp, _NoteDark.rgb * 1.15);
                float r = length(q);
                if (r < 0.72) col = _NoteColor.rgb;
                if (r < 0.72 && r > 0.64) col = _GoldColor.rgb;
                float nm = NumberMask(q, _Value, 0.5, 0.34);
                col = lerp(col, _NumberColor.rgb, nm);
                float cm = NumberMask(q - float2(-1.65, 0.70), _Value, 0.2, 0.14);
                cm = max(cm, NumberMask(q - float2(1.65, -0.70), _Value, 0.2, 0.14));
                return lerp(col, _PaperEdge.rgb, cm);
            }

            FragOut frag(v2f i)
            {
                float3 S = ObjScale();
                float3 H = 0.5 * S;

                float3 camO = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                float3 ro = i.objPos * S;
                float3 rd = normalize(ro - camO * S);
                if (unity_OrthoParams.w > 0.5)
                {
                    float3 fwdWorld = -UNITY_MATRIX_V[2].xyz;
                    float3 dO = mul((float3x3)unity_WorldToObject, fwdWorld);
                    rd = normalize(dO * S);
                }

                float t = 0.0;
                float2 h = float2(1.0, 0.0);
                bool hit = false;
                [loop]
                for (int k = 0; k < 90; k++)
                {
                    float3 pp = ro + rd * t;
                    if (any(abs(pp) > H + 0.005)) break;
                    h = Map(pp, H);
                    if (h.x < 0.0004) { hit = true; break; }
                    t += h.x * 0.85;
                }
                if (!hit) discard;

                float3 p = ro + rd * t;
                float id = h.y;
                float3 n = CalcNormal(p, H);

                // rotation-only matrix: world = R * (scaled object space)
                float3 c0 = float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20) / S.x;
                float3 c1 = float3(unity_ObjectToWorld._m01, unity_ObjectToWorld._m11, unity_ObjectToWorld._m21) / S.y;
                float3 c2 = float3(unity_ObjectToWorld._m02, unity_ObjectToWorld._m12, unity_ObjectToWorld._m22) / S.z;
                float3x3 R = float3x3(c0.x, c1.x, c2.x,
                                      c0.y, c1.y, c2.y,
                                      c0.z, c1.z, c2.z);

                float3 nW = normalize(mul(R, n));
                float3 L = normalize(LightDirWS());
                float3 Ls = normalize(mul(L, R));
                float3 Vw = normalize(-mul(R, rd));

                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;

                bool top = n.y > 0.7;
                bool bottom = n.y < -0.7;
                bool sideX = abs(n.x) > 0.7;
                bool sideZ = abs(n.z) > 0.7;

                float sT = min(H.y, H.z) * 0.05;
                float bhy = H.y - sT;
                float asp = H.x / H.z;
                float2 q = float2(p.x / H.z, p.z / H.z);
                float sw = _BandWidth * H.x;

                float3 col = _NoteColor.rgb;
                float glossMul = 0.5;

                // ---------------- paper band ----------------
                if (id > 0.5)
                {
                    col = _BandColor.rgb;
                    if (top || bottom)
                    {
                        float2 bq = float2(p.z / sw, -p.x / sw);
                        if (abs(abs(bq.y) - 0.84) < 0.035) col = _BandInk.rgb;
                        if (NumberMask(bq, _Value, 0.9, 0.62) > 0.5) col = _BandInk.rgb;
                    }
                    else if (sideZ)
                    {
                        float2 bq = float2(p.x / sw, p.y / sw);
                        if (abs(bq.x) > 0.86) col = _BandInk.rgb;
                        if (NumberMask(bq, _Value, 0.7, 0.48) > 0.5) col = _BandInk.rgb;
                    }
                    else
                    {
                        col *= 0.88;
                    }
                    glossMul = 0.7;
                }
                // ---------------- notes ----------------
                else if (top)
                {
                    col = NoteFront(q, asp, tm, Vw, _Foil);
                    if (abs(abs(q.x - 0.44) - 0.0) < 0.03 && abs(q.x - 0.44) < 0.03) glossMul = 3.0;
                }
                else if (bottom)
                {
                    col = NoteBack(q, asp);
                }
                else
                {
                    // sheet edges on the four sides
                    float layerC = (p.y + bhy) / (2.0 * bhy) * _Sheets;
                    float layer = floor(layerC);
                    float lf = frac(layerC);
                    float h1 = hash11(layer + 5.0);
                    col = lerp(_PaperEdge.rgb, _NoteColor.rgb * 1.25, 0.25 + 0.35 * h1);
                    col *= lerp(0.80, 1.0, smoothstep(0.0, 0.25, lf));
                    if (p.y > bhy - 0.012) col = _NoteColor.rgb * 0.85;
                    if (p.y < -bhy + 0.012) col = _NoteDark.rgb;
                }

                // ---------------- soft toon lighting ----------------
                float shadow = 1.0;
                if (_SoftShadows > 0.5)
                    shadow = SoftShadow(p + n * 0.003, Ls, H);
                float ao = CalcAO(p, n, H);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.65, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + Vw))), 48.0) * _Gloss * glossMul * lit;
                col += spec;

                // toon rim
                col += pow(1.0 - saturate(dot(nW, Vw)), 4.0) * 0.10;

                // ---------------- shine sweep + sparkles ----------------
                if (_Shine > 0.5)
                {
                    float sweep = p.x * 0.9 + p.z * 0.5;
                    float c = lerp(-1.2, 1.2, frac(tm * 0.25 * _ShineSpeed));
                    float shine = smoothstep(0.07, 0.0, abs(sweep - c));
                    col = lerp(col, float3(1, 1, 1), shine * 0.35 * lit);
                }
                if (_Sparkle > 0.5 && top && id < 0.5)
                {
                    float2 g = p.xz * 70.0 / H.z;
                    float2 gc = floor(g);
                    float2 gf = frac(g) - 0.5;
                    float hs = hash21(gc);
                    if (hs > 0.985)
                    {
                        float tw = pow(saturate(0.5 + 0.5 * sin(tm * 4.0 + hs * 200.0)), 3.0);
                        float star = max(1.0 - smoothstep(0.0, 0.10, length(gf)),
                                         (1.0 - smoothstep(0.0, 0.04, abs(gf.x))) * (1.0 - smoothstep(0.0, 0.35, abs(gf.y))));
                        star = max(star, (1.0 - smoothstep(0.0, 0.04, abs(gf.y))) * (1.0 - smoothstep(0.0, 0.35, abs(gf.x))));
                        col += star * tw * 0.8;
                    }
                }

                // depth of the real hit point
                float4 clip = mul(UNITY_MATRIX_VP, mul(unity_ObjectToWorld, float4(p / S, 1.0)));
                float z = clip.z / clip.w;
                z = (UNITY_NEAR_CLIP_VALUE < 0.0) ? (z * 0.5 + 0.5) : z;

                FragOut o;
                o.color = float4(saturate(col), 1.0);
                o.depth = z;
                return o;
            }
            ENDCG
        }
    }

    Fallback Off
}