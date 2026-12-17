// Recycle / Glass Bottle - raymarched transparent glass bottle inside a cube (Built-in RP and URP).
// Put on a standard Unity Cube (scale 1,1,1). The cube is only a container: only the bottle,
// its crown cap, the paper label and an optional soft ground shadow are drawn.
// The glass is a thin hollow shell: you see the front wall, the empty inside and the back wall.
// Standalone: does NOT need RecycleCommon.hlsl. Keeps the original properties and look.
Shader "Recycle/GlassBottle"
{
    Properties
    {
        _GlassColor("Glass color", Color) = (0.25, 0.65, 0.35, 1)
        _Opacity("Body opacity", Range(0, 1)) = 0.3
        _Smoothness("Smoothness", Range(0, 1)) = 0.95
        _FresnelPower("Fresnel power", Range(0.5, 8)) = 2.5
        _FresnelStrength("Fresnel strength", Range(0, 2)) = 1.2
        _EdgeWidth("Thick edge width", Range(0.01, 0.2)) = 0.08
        _EdgeStrength("Thick edge strength", Range(0, 1)) = 0.6
        _StreakStrength("Window streak", Range(0, 1)) = 0.8
        _Wrap("Light wrap", Range(0, 1)) = 0.2
        _LabelAmount("Label on/off", Range(0, 1)) = 1
        _LabelColor("Label color", Color) = (0.95, 0.9, 0.75, 1)
        _LabelBottom("Label bottom", Range(0, 1)) = 0.3
        _LabelTop("Label top", Range(0, 1)) = 0.6
        _CapColor("Crown cap color", Color) = (0.85, 0.65, 0.15, 1)

        [Header(Shape)]
        _Size("Bottle size", Range(0.8, 1.05)) = 1.0
        _BodyWidth("Body width", Range(0.8, 1.2)) = 1.0
        _WallThickness("Glass wall thickness", Range(0.006, 0.03)) = 0.014
        _LabelWrap("Label wrap around", Range(0.5, 1.0)) = 0.88
        [Toggle] _Blob("Soft ground shadow", Float) = 1
        _BlobColor("Shadow color", Color) = (0.05, 0.08, 0.06, 0.45)

        [Header(Light)]
        _LightYaw("Light yaw (degrees)", Range(0, 360)) = 127
        _LightPitch("Light pitch (degrees)", Range(5, 90)) = 58
    }

    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }

        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Back

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.5
            #include "UnityCG.cginc"

            float4 _GlassColor, _LabelColor, _CapColor, _BlobColor;
            float  _Opacity, _Smoothness, _FresnelPower, _FresnelStrength;
            float  _EdgeWidth, _EdgeStrength, _StreakStrength, _Wrap;
            float  _LabelAmount, _LabelBottom, _LabelTop, _LabelWrap;
            float  _Size, _BodyWidth, _WallThickness, _Blob;
            float  _LightYaw, _LightPitch;

            static const float GROUND = -0.40;   // y of the bottle bottom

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

            float BottleHeight()
            {
                return 0.82 * _Size;
            }

            // Solid bottle (distance < 0 inside the glass outline)
            float Outer(float3 p)
            {
                float s = _Size;
                float Ht = BottleHeight();
                float u = (p.y - GROUND) / Ht;
                float R = 0.17 * s * _BodyWidth;
                float Rn = 0.052 * s;

                float t = saturate((u - 0.5) / 0.2);
                float r = lerp(R, Rn, smoothstep(0.0, 1.0, t));      // S-shaped shoulder
                r *= 1.0 + 0.22 * smoothstep(0.92, 0.94, u);          // lip ring at the top

                float rad = length(p.xz);
                float d = (rad - r) * 0.6;
                d = smax(d, GROUND - p.y, 0.07);                      // rounded bottom edge
                d = smax(d, p.y - (GROUND + Ht), 0.01);               // flat top
                return d;
            }

            // Material ids: 0 glass, 1 crown cap, 2 ground shadow
            float2 Map(float3 p)
            {
                float s = _Size;
                float Ht = BottleHeight();
                float wall = _WallThickness;

                // hollow glass shell + thick solid base
                float o = Outer(p);
                float shell = abs(o + wall * 0.5) - wall * 0.5;
                float slab = max(o, p.y - (GROUND + 0.055 * s));
                float2 res = float2(min(shell, slab), 0.0);

                // crown cap on top of the neck
                {
                    float Rn = 0.052 * s;
                    float lipTop = GROUND + Ht;
                    float ang = atan2(p.z, p.x);
                    float capR = Rn * 1.45 * (1.0 + 0.035 * sin(ang * 12.0));
                    float2 dd = float2(length(p.xz) - (capR - 0.004), abs(p.y - (lipTop - 0.004)) - 0.018);
                    float cap = min(max(dd.x, dd.y), 0.0) + length(max(dd, 0.0)) - 0.004;
                    if (cap < res.x) res = float2(cap, 1.0);
                }

                // soft ground shadow (thin disc)
                if (_Blob > 0.5)
                {
                    float2 dd = float2(length(p.xz) - 0.27 * s, abs(p.y - (GROUND - 0.003)) - 0.003);
                    float blob = min(max(dd.x, dd.y), 0.0) + length(max(dd, 0.0));
                    if (blob < res.x) res = float2(blob, 2.0);
                }

                return res;
            }

            float3 CalcNormal(float3 p)
            {
                float2 e = float2(1.0, -1.0) * 0.001;
                return normalize(
                    e.xyy * Map(p + e.xyy).x +
                    e.yyx * Map(p + e.yyx).x +
                    e.yxy * Map(p + e.yxy).x +
                    e.xxx * Map(p + e.xxx).x);
            }

            float3 LightDirWS()
            {
                float yaw = radians(_LightYaw);
                float pit = radians(_LightPitch);
                return float3(cos(pit) * sin(yaw), sin(pit), cos(pit) * cos(yaw));
            }

            float3 FakeEnv(float3 refl, float3 sky, float3 horizon, float3 ground)
            {
                float t = refl.y;
                return (t > 0.0) ? lerp(horizon, sky, saturate(t)) : lerp(horizon, ground, saturate(-t));
            }

            float SoftBox(float3 r, float3 dir, float size)
            {
                return smoothstep(1.0 - size, 1.0 - size * 0.4, dot(r, dir));
            }

            float Hash31(float3 p)
            {
                return frac(sin(dot(p, float3(12.9898, 78.233, 37.719))) * 43758.5453);
            }

            // Shades one surface hit. Returns rgb + alpha (non-premultiplied).
            float4 ShadeLayer(float3 p, float3 n, float3 rd, float id, bool isBack)
            {
                float s = _Size;
                float Ht = BottleHeight();

                float3 nW = normalize(UnityObjectToWorldNormal(n));
                float3 V = normalize(UnityObjectToWorldDir(-rd));
                if (dot(nW, V) < 0.0) nW = -nW;                     // always face the camera
                float3 L = normalize(LightDirWS());

                float ndv = saturate(dot(nW, V));
                float diffuse = saturate((dot(nW, L) + _Wrap) / (1.0 + _Wrap));
                float powr = lerp(24.0, 600.0, _Smoothness * _Smoothness);
                float spec = pow(saturate(dot(nW, normalize(L + V))), powr) * _Smoothness;

                // ---------------- ground shadow ----------------
                if (id > 1.5)
                {
                    float rad = length(p.xz) / (0.27 * s);
                    float a = _BlobColor.a * (1.0 - smoothstep(0.25, 1.0, rad));
                    return float4(_BlobColor.rgb, a);
                }

                // ---------------- crown cap ----------------
                if (id > 0.5)
                {
                    float ang = atan2(p.z, p.x);
                    float3 col = _CapColor.rgb * (diffuse + 0.25) + spec * 1.2;
                    col *= 0.92 + 0.08 * sin(ang * 12.0 * 2.0);          // ridges
                    return float4(col, 1.0);
                }

                // ---------------- glass ----------------
                float fr = pow(1.0 - ndv, _FresnelPower);
                float3 refl = reflect(-V, nW);
                float3 env = FakeEnv(refl, float3(1.0, 1.0, 1.0), float3(0.8, 0.85, 0.85), float3(0.25, 0.28, 0.25));
                env += SoftBox(refl, normalize(float3(-0.5, 0.6, 0.6)), 0.12) * 1.2;
                env += SoftBox(refl, normalize(float3(0.6, 0.4, 0.5)), 0.08) * 0.8;

                float ang01 = atan2(p.z, p.x) / 6.28318 + 0.5;
                float ub = (p.y - GROUND) / Ht;                          // 0 bottom .. 1 top
                float side = 1.0 - saturate(abs(n.y) * 1.5);

                // diagonal window streak, wraps seamlessly around the bottle
                float streak = (1.0 - smoothstep(0.0, 0.045, abs(frac(ang01 + ub * 0.25) - 0.3)));
                streak *= side * _StreakStrength;

                // tiny trapped bubbles
                float bub = step(0.992, Hash31(floor(p * 55.0))) * 0.5 * side;

                // thick edge (silhouette) and thick glass at the base
                float edge = 1.0 - smoothstep(0.0, _EdgeWidth * 3.0, ndv);
                float baseThick = 1.0 - smoothstep(0.045 * s, 0.09 * s, p.y - GROUND);

                float3 tint = _GlassColor.rgb;
                float3 col = tint * (diffuse * 0.35 + 0.15)
                           + env * (0.1 + fr * _FresnelStrength)
                           + spec * 1.5
                           + streak * 0.6
                           + bub;
                col = lerp(col, tint * 0.5, edge * _EdgeStrength);

                float alpha = _Opacity + fr * 0.5 + edge * _EdgeStrength * 0.5
                            + baseThick * 0.35 + spec + streak * 0.4 + bub;

                if (isBack) col *= 0.85;

                // paper label wrapped around the body (gap at the back)
                float ubBody = (p.y - GROUND) / (0.5 * Ht);
                float inBand = smoothstep(_LabelBottom - 0.005, _LabelBottom + 0.005, ubBody)
                             * (1.0 - smoothstep(_LabelTop - 0.005, _LabelTop + 0.005, ubBody));
                float gap = (1.0 - _LabelWrap) * 0.5;
                float inWrap = step(gap, abs(ang01 - 0.75));
                float lab = _LabelAmount * inBand * inWrap * side;

                float labLine = step(0.5, frac(ubBody * 40.0)) * 0.12;
                float3 labCol = (_LabelColor.rgb - labLine) * (diffuse * 0.9 + 0.1);
                if (isBack) labCol *= 0.8;

                col = lerp(col, labCol, lab);
                alpha = lerp(alpha, 1.0, saturate(lab));

                return float4(col, saturate(alpha));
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

                // ---------------- first hit (front wall / cap / shadow) ----------------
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

                float3 p1 = ro + rd * t;
                float id1 = h.y;
                float4 front = ShadeLayer(p1, CalcNormal(p1), rd, id1, false);

                // depth of the first hit
                float4 clip = mul(UNITY_MATRIX_VP, mul(unity_ObjectToWorld, float4(p1, 1.0)));
                float z = clip.z / clip.w;
                z = (UNITY_NEAR_CLIP_VALUE < 0.0) ? (z * 0.5 + 0.5) : z;

                // ---------------- second hit: look through the hollow glass ----------------
                float3 backCol = float3(0, 0, 0);
                float backA = 0.0;
                if (id1 < 0.5 && front.a < 0.995)
                {
                    float t2 = t + _WallThickness * 2.0 + 0.012;
                    float3 ps = ro + rd * t2;
                    if (all(abs(ps) < 0.505) && Map(ps).x > 0.0)
                    {
                        bool hit2 = false;
                        float2 h2 = float2(1.0, 0.0);
                        [loop]
                        for (int j = 0; j < 90; j++)
                        {
                            float3 pp2 = ro + rd * t2;
                            if (any(abs(pp2) > 0.505)) break;
                            h2 = Map(pp2);
                            if (h2.x < 0.0007) { hit2 = true; break; }
                            t2 += h2.x;
                        }
                        if (hit2)
                        {
                            float3 p2 = ro + rd * t2;
                            float4 back = ShadeLayer(p2, CalcNormal(p2), rd, h2.y, true);
                            backCol = back.rgb;
                            backA = back.a;
                        }
                    }
                }

                // blend the back layer behind the front layer
                float outA = front.a + backA * (1.0 - front.a);
                float3 outC = (front.rgb * front.a + backCol * backA * (1.0 - front.a)) / max(outA, 0.0001);

                FragOut o;
                o.color = float4(outC, saturate(outA));
                o.depth = z;
                return o;
            }
            ENDCG
        }
    }

    Fallback Off
}