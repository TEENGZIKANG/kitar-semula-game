// Toon Tree - raymarched tree inside a cube, ToonHouse-style soft toon shading.
// Built-in RP and URP. Put on a standard Unity Cube (scale 1,1,1).
// The cube is only a container: only the grass patch, trunk and foliage are drawn.
// Three tree types: round (broadleaf), pine (stacked cones), cypress (tall slender).
// Use a different _Seed (and Lean / Height) per cube so a forest does not look copy-pasted.
Shader "Custom/ToonTree"
{
    Properties
    {
        [Header(Colors)]
        _LeafColor   ("Leaf (shade)",    Color) = (0.30, 0.62, 0.30, 1)
        _LeafColor2  ("Leaf (light)",    Color) = (0.55, 0.80, 0.35, 1)
        _TrunkColor  ("Trunk",           Color) = (0.50, 0.34, 0.22, 1)
        _FruitColor  ("Fruit / flowers", Color) = (0.90, 0.25, 0.25, 1)
        _GroundColor ("Grass patch",     Color) = (0.73, 0.87, 0.61, 1)

        [Header(Shape)]
        [IntRange] _TreeType ("Type: 0 round, 1 pine, 2 cypress", Range(0, 2)) = 0
        _TreeHeight  ("Tree height",  Range(0.5, 0.88)) = 0.78
        _CanopyWidth ("Canopy width", Range(0.12, 0.28)) = 0.20
        [IntRange] _Blobs ("Leaf clumps (round)", Range(3, 7)) = 6
        [IntRange] _PineTiers ("Pine tiers", Range(2, 5)) = 4
        _Lean ("Lean", Range(-0.12, 0.12)) = 0.02
        _LeafPuff ("Leaf puffiness", Range(0, 1)) = 0.6
        _Seed ("Shape seed", Range(0, 10)) = 2
        _Snow ("Snow", Range(0, 1)) = 0
        [Toggle] _Fruit ("Fruit / flowers", Float) = 0

        [Header(Ground)]
        [Toggle] _GroundPatch ("Grass patch", Float) = 1
        _PatchSize ("Patch size", Range(0.15, 0.45)) = 0.32

        [Header(Wind)]
        [Toggle] _Animate ("Sway in the wind", Float) = 1
        _Wind ("Wind strength", Range(0, 1)) = 0.4

        [Header(Soft Toon Shading)]
        _LightYaw   ("Light yaw (degrees)",   Range(0, 360)) = 127
        _LightPitch ("Light pitch (degrees)", Range(5, 90))  = 58
        _ShadowColor ("Shadow tint", Color) = (0.55, 0.60, 0.85, 1)
        _ShadowThreshold ("Shadow threshold", Range(0, 1)) = 0.45
        _ShadowSoftness ("Shadow softness", Range(0.001, 0.5)) = 0.25
        _Gloss ("Gloss", Range(0, 1)) = 0.1
        [Toggle] _SoftShadows ("Cast soft shadows (slower)", Float) = 0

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
            float4 _LeafColor, _LeafColor2, _TrunkColor, _FruitColor, _GroundColor;
            float  _TreeType, _TreeHeight, _CanopyWidth, _Blobs, _PineTiers;
            float  _Lean, _LeafPuff, _Seed, _Snow, _Fruit;
            float  _GroundPatch, _PatchSize, _Animate, _Wind;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;
            float _NightAmount, _UseGlobalNight;
            float4 _NightTint;

            static const float GROUND = -0.42;   // y of the ground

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
            float smin(float a, float b, float k)
            {
                float h = max(k - abs(a - b), 0.0) / k;
                return min(a, b) - h * h * k * 0.25;
            }

            float smax(float a, float b, float k)
            {
                return -smin(-a, -b, k);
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

            float Hash11(float x)
            {
                return frac(sin(x * 12.9898) * 43758.5453);
            }

            float Hash31(float3 p)
            {
                return frac(sin(dot(p, float3(12.9898, 78.233, 37.719))) * 43758.5453);
            }

            bool Is(float a, float b)
            {
                return abs(a - b) < 0.5;
            }

            // Material ids: 0 grass patch, 1 trunk, 2 foliage
            float2 Map(float3 p)
            {
                float H = _TreeHeight;
                float R = _CanopyWidth;
                float seed = _Seed;
                float type = floor(_TreeType + 0.5);
                float tm = (_Animate > 0.5) ? _Time.y : 0.0;

                // wind sway + lean: shear that grows with height
                float hf = saturate((p.y - GROUND) / H);
                float sway = _Wind * 0.03 * sin(tm * 1.6 + p.y * 2.0 + seed) * hf * hf;
                float3 q = p;
                q.x -= sway + _Lean * 0.5 * (p.y - GROUND);

                float d = 100.0;
                float id = 2.0;

                // ---------------- grass patch ----------------
                float dG = 100.0;
                if (_GroundPatch > 0.5)
                {
                    dG = sdCylY(p - float3(0.0, GROUND - 0.012, 0.0), _PatchSize, 0.012);
                }

                // ---------------- trunk ----------------
                float trunkH = H * ((type < 0.5) ? 0.42 : ((type < 1.5) ? 0.20 : 0.26));
                float ty = saturate((q.y - GROUND) / trunkH);
                float rr = lerp(0.048, 0.030, ty) + 0.03 * pow(1.0 - ty, 6.0);
                float dT = (length(q.xz) - rr) * 0.8;
                dT = smax(dT, q.y - (GROUND + trunkH + 0.10 * H), 0.02);
                dT = max(dT, (GROUND - 0.01) - q.y);

                // ---------------- foliage ----------------
                float dF = 100.0;
                float bump = sin(q.x * 38.0 + seed) * sin(q.y * 34.0 + 1.3) * sin(q.z * 40.0 - seed + 2.1);

                if (type < 0.5)
                {
                    // round tree: ellipsoid + smooth clumps
                    float cyc = GROUND + H * 0.64;
                    dF = sdEllipsoid(q - float3(0.0, cyc, 0.0), float3(R * 0.8, R * 0.62, R * 0.8));
                    float nB = floor(_Blobs + 0.5);
                    for (int i = 0; i < 7; i++)
                    {
                        if (i < nB)
                        {
                            float a = i * 2.3999 + seed;
                            float hh = Hash11(i * 7.31 + seed * 3.1);
                            float rad = R * (0.55 + 0.2 * hh);
                            float off = R * 0.62 * (0.6 + 0.4 * hh);
                            float3 c = float3(cos(a) * off, cyc + (hh - 0.35) * R * 0.7, sin(a) * off);
                            float blob = (length(q - c) - rad * 0.7) * 0.9;
                            dF = smin(dF, blob, 0.07);
                        }
                    }
                }
                else if (type < 1.5)
                {
                    // pine: stacked scalloped cones
                    float n = floor(_PineTiers + 0.5);
                    float y0 = GROUND + H * 0.14;
                    float Lh = H * 0.86;
                    float tierH = Lh / (1.0 + (n - 1.0) * 0.55);
                    float step = tierH * 0.55;
                    float ang = atan2(q.z, q.x);
                    for (int j = 0; j < 5; j++)
                    {
                        if (j < n)
                        {
                            float fj = j;
                            float bottom = y0 + fj * step;
                            float Ri = R * (1.15 - 0.62 * fj / max(n - 1.0, 1.0));
                            float yy = q.y - bottom;
                            float t = saturate(yy / tierH);
                            float r = Ri * (1.0 - t) * (1.0 + 0.06 * sin(ang * 7.0 + fj * 2.0));
                            float cone = (length(q.xz) - r) * 0.75;
                            cone = smax(cone, -yy, 0.015);
                            cone = smax(cone, yy - tierH, 0.01);
                            dF = smin(dF, cone, 0.03);
                        }
                    }
                }
                else
                {
                    // cypress: tall slender ellipsoid
                    float cyc = GROUND + H * 0.52;
                    dF = sdEllipsoid(q - float3(0.0, cyc, 0.0), float3(R * 0.55, H * 0.46, R * 0.55));
                    dF = smax(dF, (GROUND + H * 0.10) - q.y, 0.04);
                }
                dF += bump * 0.014 * _LeafPuff;

                // pick the nearest part
                d = dG; id = 0.0;
                if (dT < d) { d = dT; id = 1.0; }
                if (dF < d) { d = dF; id = 2.0; }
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
                for (int k = 0; k < 100; k++)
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

                float H = _TreeHeight;
                float3 col = _GroundColor.rgb;
                float glossMul = 0.0;

                // ---------------- grass patch ----------------
                if (Is(id, 0.0))
                {
                    col = _GroundColor.rgb;
                    float rad = length(p.xz) / max(_PatchSize, 0.01);
                    col *= lerp(1.0, 0.92, smoothstep(0.6, 1.0, rad));          // slightly darker edge
                    if (Hash31(floor(p * 60.0)) > 0.96) col = lerp(col, float3(1, 1, 1), 0.25);
                }
                // ---------------- trunk ----------------
                else if (Is(id, 1.0))
                {
                    col = _TrunkColor.rgb;
                    float ang = atan2(p.z, p.x);
                    col *= lerp(0.8, 1.0, step(0.5, frac(ang * 1.9 + p.y * 3.0)));   // bark stripes
                }
                // ---------------- foliage ----------------
                else
                {
                    float gy = saturate((p.y - (GROUND + H * 0.3)) / (H * 0.7));
                    col = lerp(_LeafColor.rgb, _LeafColor2.rgb, gy);

                    float hs = Hash31(floor(p * 46.0));
                    if (hs > 0.93) col = lerp(col, _LeafColor2.rgb * 1.1, 0.5);       // light leaf spots
                    if (hs < 0.06) col *= 0.85;                                        // dark leaf spots

                    if (_Fruit > 0.5 && Hash31(floor(p * 30.0) + 7.0) > 0.985)
                        col = _FruitColor.rgb;

                    col = lerp(col, float3(1, 1, 1), _Snow * smoothstep(0.35, 0.7, nW.y));
                    glossMul = 0.5;
                }

                // ---------------- soft toon lighting ----------------
                float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                float shadow = (_SoftShadows > 0.5) ? SoftShadow(p + n * 0.004, Lo) : 1.0;
                float ao = CalcAO(p, n);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.55, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + V))), 32.0) * _Gloss * glossMul * lit;
                col += spec;

                // write depth of the real hit point
                float4 clip = mul(UNITY_MATRIX_VP, mul(unity_ObjectToWorld, float4(p, 1.0)));
                float z = clip.z / clip.w;
                z = (UNITY_NEAR_CLIP_VALUE < 0.0) ? (z * 0.5 + 0.5) : z;

                FragOut o;
                float night = lerp(_NightAmount, _TownNightAmount, _UseGlobalNight);
                col *= lerp(float3(1.0, 1.0, 1.0), _NightTint.rgb, night);
                o.color = float4(col, 1.0);
                o.depth = z;
                return o;
            }
            ENDCG
        }
    }

    Fallback Off
}