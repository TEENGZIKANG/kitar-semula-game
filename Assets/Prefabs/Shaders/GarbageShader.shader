// Recycle / Rubbish Bag - raymarched garbage bag inside a cube (Built-in RP and URP).
// Put on a standard Unity Cube (scale 1,1,1). The cube is only a container: only the
// bag, its gathered neck, the twist tie and an optional ground blob are drawn.
// Standalone: does NOT need RecycleCommon.hlsl.
// Keeps the original properties and look (dark plastic, sheen, wrap lighting, yellow tie).
Shader "Recycle/RubbishBag"
{
    Properties
    {
        _BagColor("Bag color", Color) = (0.04, 0.045, 0.06, 1)
        _SheenColor("Sheen color", Color) = (0.25, 0.3, 0.45, 1)
        _Smoothness("Smoothness", Range(0, 1)) = 0.75
        _Bulge("Puffy bulge", Range(0, 1)) = 0.5
        _WrinkleFreq("Wrinkle frequency", Range(1, 12)) = 5
        _WrinkleStrength("Wrinkle strength", Range(0, 1)) = 0.35
        _SheenPower("Sheen power", Range(0.5, 6)) = 2.5
        _TieColor("Tie color", Color) = (0.95, 0.8, 0.15, 1)
        _Wrap("Light wrap", Range(0, 1)) = 0.35

        [Header(Shape)]
        _Size("Bag size", Range(0.8, 1.15)) = 1.0
        _NeckHeight("Neck height", Range(0.7, 1.3)) = 1.0
        _Lumpiness("Lumps (trash inside)", Range(0, 1)) = 0.5
        _Lean("Neck lean", Range(-0.3, 0.3)) = 0.08
        _Seed("Shape seed (different bags)", Range(0, 10)) = 1.5
        [Toggle] _Tie("Twist tie", Float) = 1
        [Toggle] _Blob("Ground shadow blob", Float) = 1
        _BlobColor("Blob color", Color) = (0.10, 0.10, 0.13, 1)

        [Header(Light)]
        _LightYaw("Light yaw (degrees)", Range(0, 360)) = 127
        _LightPitch("Light pitch (degrees)", Range(5, 90)) = 58
        [Toggle] _SoftShadows("Self shadow (slower)", Float) = 1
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

            float4 _BagColor, _SheenColor, _TieColor, _BlobColor;
            float  _Smoothness, _Bulge, _WrinkleFreq, _WrinkleStrength, _SheenPower, _Wrap;
            float  _Size, _NeckHeight, _Lumpiness, _Lean, _Seed, _Tie, _Blob;
            float  _LightYaw, _LightPitch, _SoftShadows;

            static const float GROUND = -0.39;   // y of the floor the bag sits on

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

            float sdCapsule(float3 p, float3 a, float3 b, float r)
            {
                float3 pa = p - a;
                float3 ba = b - a;
                float h = saturate(dot(pa, ba) / dot(ba, ba));
                return length(pa - ba * h) - r;
            }

            bool Is(float a, float b)
            {
                return abs(a - b) < 0.5;
            }

            // Material ids: 0 bag, 1 tie, 2 ground blob
            float2 Map(float3 p)
            {
                float s = _Size;
                float nh = _NeckHeight;
                float seed = _Seed;

                float bodyTop = GROUND + 0.532 * s;

                // lean the neck sideways (only the upper part moves)
                float3 q = p;
                q.x -= _Lean * max(q.y - (bodyTop - 0.10), 0.0);

                // ---------------- body: puffy, slumped bag ----------------
                float ry = 0.28 * s;
                float cy = GROUND + ry * 0.9;
                float3 b = q - float3(0.0, cy, 0.0);
                float sag = 1.0 + 0.18 * saturate(-b.y / ry);       // wider at the bottom
                b.xz /= sag;

                float3 rr = float3(0.33 * s, ry, 0.30 * s);
                float n = lerp(3.4, 2.0, _Bulge);                   // low bulge = boxier, high = rounder
                float3 a = pow(abs(b / rr) + 0.0001, float3(n, n, n));
                float f = pow(a.x + a.y + a.z, 1.0 / n);
                float dBody = (f - 1.0) * min(rr.x, min(rr.y, rr.z)) * 0.55;
                dBody = smax(dBody, -(q.y - GROUND), 0.05);         // flat base

                // lumps from the trash inside
                float lump = sin(q.x * 10.0 + seed) * sin(q.y * 9.0 + seed * 1.7) * sin(q.z * 11.0 + seed * 0.6)
                           + 0.5 * sin(q.x * 21.0 - seed) * sin(q.z * 19.0 + seed * 2.0) * sin(q.y * 17.0);
                dBody += lump * _Lumpiness * 0.018;

                // ---------------- gathered neck with a ruffled top ----------------
                float neckY0 = bodyTop - 0.06 * s;
                float tieY = bodyTop + 0.10 * nh;
                float topY = tieY + 0.095 * nh;

                float rad = length(q.xz);
                float ang = atan2(q.z, q.x);
                float t1 = saturate((q.y - neckY0) / max(tieY - neckY0, 0.01));
                float t2 = saturate((q.y - tieY) / max(topY - tieY, 0.01));
                float rBase = lerp(0.13 * s, 0.045 * s, smoothstep(0.0, 1.0, t1));
                float rProf = (q.y < tieY) ? rBase : lerp(0.045 * s, 0.10 * s, t2 * t2);
                float foldAmp = 0.07 + 0.14 * t2 + 0.05 * t1;
                float fold = 1.0 + foldAmp * (sin(ang * 9.0 + q.y * 20.0 + seed) + 0.5 * sin(ang * 4.0 - seed * 1.3)) * 0.8;

                float dNeck = (rad - rProf * fold) * 0.6;
                dNeck = smax(dNeck, q.y - topY, 0.02);
                dNeck = max(dNeck, (neckY0 - 0.08) - q.y);

                float d = smin(dBody, dNeck, 0.07);

                // plastic wrinkles
                float fr = _WrinkleFreq;
                float wr = sin(q.x * fr * 3.0 + sin(q.y * fr * 2.0 + seed) * 2.0)
                         * sin(q.z * fr * 3.0 + sin(q.y * fr * 2.5 - seed) * 2.0)
                         + 0.5 * sin((q.x + q.z) * fr * 5.0 + q.y * fr * 4.0);
                d += wr * _WrinkleStrength * 0.005;

                float2 res = float2(d, 0.0);

                // ---------------- twist tie ----------------
                if (_Tie > 0.5)
                {
                    float ring = length(float2(rad - 0.052 * s, q.y - tieY)) - 0.014;
                    float tail1 = sdCapsule(q, float3(0.045 * s, tieY, 0.02), float3(0.13 * s, tieY + 0.04, 0.06), 0.008);
                    float tail2 = sdCapsule(q, float3(-0.045 * s, tieY, -0.02), float3(-0.12 * s, tieY + 0.05, -0.07), 0.008);
                    float dTie = min(ring, min(tail1, tail2));
                    if (dTie < res.x) res = float2(dTie, 1.0);
                }

                // ---------------- ground blob (contact shadow) ----------------
                if (_Blob > 0.5)
                {
                    float blob = sdCylY(p - float3(0.0, GROUND - 0.003, 0.0), 0.30 * s, 0.003);
                    if (blob < res.x) res = float2(blob, 2.0);
                }

                return res;
            }

            float3 CalcNormal(float3 p)
            {
                float2 e = float2(1.0, -1.0) * 0.0012;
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
                return saturate(1.0 - 3.0 * occ);
            }

            float SoftShadow(float3 ro, float3 rd)
            {
                float res = 1.0;
                float t = 0.015;
                [loop]
                for (int i = 0; i < 22; i++)
                {
                    float h = Map(ro + rd * t).x;
                    res = min(res, 9.0 * h / t);
                    t += clamp(h, 0.012, 0.09);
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

            // simple sky / horizon / ground reflection
            float3 FakeEnv(float3 refl, float3 sky, float3 horizon, float3 ground)
            {
                float t = refl.y;
                return (t > 0.0) ? lerp(horizon, sky, saturate(t)) : lerp(horizon, ground, saturate(-t));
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
                    t += h.x * 0.85;
                }
                if (!hit) discard;

                float3 p = ro + rd * t;
                float id = h.y;
                float3 n = CalcNormal(p);

                float3 nW = normalize(UnityObjectToWorldNormal(n));
                float3 L = normalize(LightDirWS());
                float3 V = normalize(UnityObjectToWorldDir(-rd));

                float3 col;

                if (Is(id, 2.0))
                {
                    // flat ground blob, darker in the middle
                    float rad = length(p.xz) / (0.30 * _Size);
                    col = lerp(_BlobColor.rgb * 0.7, _BlobColor.rgb * 1.8, smoothstep(0.35, 1.0, rad));
                }
                else
                {
                    float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                    float shadow = (_SoftShadows > 0.5) ? SoftShadow(p + n * 0.004, Lo) : 1.0;
                    float ao = CalcAO(p, n);

                    float ndl = dot(nW, L);
                    float diffuse = saturate((ndl + _Wrap) / (1.0 + _Wrap)) * shadow;
                    float3 amb = lerp(float3(0.10, 0.10, 0.13), float3(0.22, 0.24, 0.30), nW.y * 0.5 + 0.5);

                    // plastic sheen + fake environment reflection
                    float fr = pow(1.0 - saturate(dot(nW, V)), _SheenPower);
                    float3 refl = reflect(-V, nW);
                    float3 env = FakeEnv(refl, float3(0.5, 0.55, 0.7), float3(0.25, 0.27, 0.32), float3(0.05, 0.05, 0.06));
                    float box = smoothstep(0.80, 0.95, dot(refl, normalize(float3(-0.4, 0.8, 0.4))));
                    env += box * 0.9;

                    // specular highlight
                    float powr = lerp(16.0, 400.0, _Smoothness * _Smoothness);
                    float spec = pow(saturate(dot(nW, normalize(L + V))), powr) * _Smoothness * shadow;

                    if (Is(id, 1.0))
                    {
                        // twist tie: smooth coloured wire
                        col = _TieColor.rgb * (diffuse + amb * 0.6) * lerp(0.7, 1.0, ao) + spec * 0.5;
                    }
                    else
                    {
                        col = _BagColor.rgb * (diffuse + amb * 0.5)
                            + _SheenColor.rgb * fr * 0.8
                            + env * (0.06 + fr * 0.3)
                            + spec * 1.4;

                        // darker towards the bottom and in the folds
                        col *= lerp(0.6, 1.0, smoothstep(GROUND, GROUND + 0.22, p.y));
                        col *= lerp(0.55, 1.0, ao);
                    }
                }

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