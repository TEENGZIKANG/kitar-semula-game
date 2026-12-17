// Toon Dumpster Area - Built-in RP and URP
// Put on a standard Unity Cube (scale 1,1,1). Open side faces +Z (and +X),
// fence walls are on the back (-Z) and left (-X) so an isometric camera
// looking from the front-right sees straight into the area.
// Contains: concrete pad, wooden fence with a warning sign, a big dumpster with a
// rattling open lid + overflowing bags, a blue recycling bin, paper balls.
// Animated: lid rattle, buzzing flies, stink puffs, and a paper sheet blowing across the ground.
Shader "Custom/ToonDumpsterArea"
{
    Properties
    {
        _GroundColor    ("Concrete pad",   Color) = (0.62, 0.62, 0.60, 1)
        _FenceColor     ("Fence boards",   Color) = (0.70, 0.50, 0.32, 1)
        _PostColor      ("Fence posts",    Color) = (0.50, 0.34, 0.22, 1)
        _BinColor       ("Dumpster body",  Color) = (0.25, 0.60, 0.35, 1)
        _BinDark        ("Dumpster lid",   Color) = (0.16, 0.42, 0.25, 1)
        _WheelColor     ("Wheels",         Color) = (0.15, 0.15, 0.17, 1)
        _BagColor       ("Garbage bags",   Color) = (0.22, 0.24, 0.32, 1)
        _RecycleColor   ("Recycling bin",  Color) = (0.25, 0.50, 0.85, 1)
        _PaperColor     ("Paper",          Color) = (0.96, 0.95, 0.88, 1)
        _StinkColor     ("Stink cloud",    Color) = (0.55, 0.85, 0.30, 1)
        _SignColor      ("Warning sign",   Color) = (1.00, 0.82, 0.20, 1)
        _OutlineColor   ("Outline",        Color) = (0.12, 0.08, 0.06, 1)
        _OutlineWidth   ("Outline width",  Range(0.002, 0.03)) = 0.01
        _AnimSpeed      ("Animation speed", Range(0.0, 3.0)) = 1.0
        _Bands          ("Light bands",    Range(2, 5)) = 3
        _ShadowAmount   ("Shadow darkness", Range(0, 1)) = 0.45
        _RimStrength    ("Rim light",      Range(0, 1)) = 0.2
        _LightDir       ("Light direction (world)", Vector) = (0.4, 0.8, -0.3, 0)
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="AlphaTest" }
        Cull Back
        ZWrite On

        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            fixed4 _GroundColor, _FenceColor, _PostColor, _BinColor, _BinDark, _WheelColor;
            fixed4 _BagColor, _RecycleColor, _PaperColor, _StinkColor;
            fixed4 _SignColor, _OutlineColor;
            float _OutlineWidth, _AnimSpeed, _Bands, _ShadowAmount, _RimStrength;
            float4 _LightDir;

            struct appdata { float4 vertex : POSITION; };
            struct v2f
            {
                float4 pos : SV_POSITION;
                float3 objPos : TEXCOORD0;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.objPos = v.vertex.xyz;
                return o;
            }

            // Material ids
            // 0 ground, 1 fence boards, 2 post, 3 dumpster body, 4 dumpster lid/rim,
            // 5 garbage bag, 7 recycling bin, 8 paper, 9 stink,
            // 10 sign plate, 11 black (flies, exclamation mark), 12 wheel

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

            float sdEllipsoid(float3 p, float3 r)
            {
                return (length(p / r) - 1.0) * min(r.x, min(r.y, r.z));
            }

            float2 Rot(float2 v, float a)
            {
                float c = cos(a);
                float s = sin(a);
                return float2(c * v.x - s * v.y, s * v.x + c * v.y);
            }

            float2 Un(float2 a, float2 b)
            {
                return (a.x < b.x) ? a : b;
            }

            float Post(float3 q)
            {
                return sdRoundBox(q - float3(0, -0.125, 0), float3(0.03, 0.285, 0.03), 0.01);
            }

            float2 Map(float3 p)
            {
                float tm = _Time.y * _AnimSpeed;
                float2 res;

                // ----- concrete pad -----
                float ground = sdRoundBox(p - float3(0, -0.45, 0), float3(0.495, 0.04, 0.495), 0.01);
                res = float2(ground, 0.0);

                // ----- fence (back and left) -----
                float fenceBack = sdRoundBox(p - float3(0, -0.15, -0.46), float3(0.48, 0.26, 0.02), 0.004);
                res = Un(res, float2(fenceBack, 1.0));
                float fenceLeft = sdRoundBox(p - float3(-0.46, -0.15, 0), float3(0.02, 0.26, 0.46), 0.004);
                res = Un(res, float2(fenceLeft, 1.0));

                float posts = Post(float3(abs(p.x) - 0.15, p.y, p.z + 0.46));
                posts = min(posts, Post(float3(abs(p.x) - 0.46, p.y, p.z + 0.46)));
                posts = min(posts, Post(float3(p.x + 0.46, p.y, abs(p.z) - 0.15)));
                posts = min(posts, Post(float3(p.x + 0.46, p.y, abs(p.z) - 0.46)));
                res = Un(res, float2(posts, 2.0));

                // ----- warning sign on the back fence -----
                float plate = sdRoundBox(p - float3(-0.25, -0.05, -0.432), float3(0.06, 0.06, 0.008), 0.006);
                res = Un(res, float2(plate, 10.0));
                float bar = sdRoundBox(p - float3(-0.25, -0.035, -0.424), float3(0.008, 0.028, 0.008), 0.003);
                res = Un(res, float2(bar, 11.0));
                float dotM = length(p - float3(-0.25, -0.09, -0.424)) - 0.009;
                res = Un(res, float2(dotM, 11.0));

                // ----- big dumpster -----
                float binBody = sdRoundBox(p - float3(0.18, -0.19, -0.25), float3(0.20, 0.17, 0.14), 0.02);
                res = Un(res, float2(binBody, 3.0));
                float rim = sdRoundBox(p - float3(0.18, -0.025, -0.25), float3(0.21, 0.012, 0.15), 0.01);
                res = Un(res, float2(rim, 4.0));

                float wheels = sdCylX(float3(abs(p.x - 0.18) - 0.17, p.y + 0.385, p.z + 0.12), 0.025, 0.012);
                res = Un(res, float2(wheels, 12.0));

                // open lid that rattles on its hinge (back top edge)
                {
                    float a = 1.65 + 0.06 * sin(tm * 2.5);
                    float ca = cos(a);
                    float sa = sin(a);
                    float3 q = p - float3(0.18, -0.02, -0.39);
                    float zl = q.z * ca + q.y * sa;
                    float yl = -q.z * sa + q.y * ca;
                    float lid = sdRoundBox(float3(q.x, yl - 0.012, zl - 0.15), float3(0.21, 0.012, 0.15), 0.008);
                    res = Un(res, float2(lid * 0.9, 4.0));
                }

                // garbage overflowing the dumpster
                float over1 = sdEllipsoid(p - float3(0.10, 0.005, -0.25), float3(0.08, 0.07, 0.08));
                float over2 = sdEllipsoid(p - float3(0.25, 0.0, -0.28), float3(0.07, 0.06, 0.07));
                float over3 = sdEllipsoid(p - float3(0.19, 0.04, -0.20), float3(0.05, 0.045, 0.05));
                res = Un(res, float2(min(over1, min(over2, over3)), 5.0));

                // ----- blue recycling bin with paper poking out -----
                float recBody = sdRoundBox(p - float3(-0.27, -0.28, -0.22), float3(0.09, 0.11, 0.08), 0.015);
                res = Un(res, float2(recBody, 7.0));
                float recLid = sdRoundBox(p - float3(-0.27, -0.167, -0.22), float3(0.10, 0.012, 0.09), 0.008);
                res = Un(res, float2(recLid, 7.0));
                float sheet = sdRoundBox(p - float3(-0.27, -0.12, -0.22), float3(0.04, 0.038, 0.004), 0.002);
                res = Un(res, float2(sheet, 8.0));

                // ----- paper balls on the ground -----
                float b1 = length(p - float3(-0.20, -0.385, 0.20)) - 0.025;
                float b2 = length(p - float3(-0.30, -0.388, 0.33)) - 0.022;
                float b3 = length(p - float3(0.20, -0.39, 0.38)) - 0.02;
                res = Un(res, float2(min(b1, min(b2, b3)), 8.0));

                // ----- paper sheet blowing across the front of the pad -----
                {
                    float x = lerp(-0.38, 0.38, frac(tm * 0.1));
                    float z = 0.40 + 0.04 * sin(tm * 1.7);
                    float y = -0.395 + 0.03 * abs(sin(tm * 4.0));
                    float3 q = p - float3(x, y, z);
                    q.xz = Rot(q.xz, tm * 2.0);
                    float sh = sdRoundBox(q, float3(0.04, 0.004, 0.03), 0.002);
                    res = Un(res, float2(sh * 0.8, 8.0));
                }

                // ----- buzzing flies -----
                for (int i = 0; i < 3; i++)
                {
                    float ang = tm * 3.0 + i * 2.1;
                    float3 c = float3(0.32, -0.20, 0.15)
                             + float3(0.07 * cos(ang), 0.02 * sin(ang * 2.0), 0.07 * sin(ang));
                    float fly = length(p - c) - 0.008;
                    res = Un(res, float2(fly, 11.0));
                }

                // ----- rising stink puffs above the dumpster -----
                for (int j = 0; j < 3; j++)
                {
                    float f = frac(tm * 0.2 + j / 3.0);
                    float3 c = float3(0.18 + 0.04 * sin(f * 6.28 + j), 0.10 + 0.30 * f, -0.20);
                    float r = 0.010 + 0.022 * sin(f * 3.14159);
                    float puff = length(p - c) - r;
                    res = Un(res, float2(puff, 9.0));
                }

                return res;
            }

            float3 CalcNormal(float3 p)
            {
                float e = 0.002;
                float3 n;
                n.x = Map(p + float3(e, 0, 0)).x - Map(p - float3(e, 0, 0)).x;
                n.y = Map(p + float3(0, e, 0)).x - Map(p - float3(0, e, 0)).x;
                n.z = Map(p + float3(0, 0, e)).x - Map(p - float3(0, 0, e)).x;
                return normalize(n);
            }

            bool Is(float a, float b)
            {
                return abs(a - b) < 0.5;
            }

            fixed4 frag(v2f i, out float outDepth : SV_Depth) : SV_Target
            {
                float3 ro = i.objPos;
                float3 rd;
                if (unity_OrthoParams.w > 0.5)
                {
                    float3 camFwdWorld = -UNITY_MATRIX_V[2].xyz;
                    rd = normalize(mul((float3x3)unity_WorldToObject, camFwdWorld));
                }
                else
                {
                    float3 camObj = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                    rd = normalize(i.objPos - camObj);
                }

                float t = 0.0;
                float minD = 100000.0;
                float2 h = float2(100000.0, -1.0);
                bool hit = false;

                for (int s = 0; s < 96; s++)
                {
                    float3 pp = ro + rd * t;
                    h = Map(pp);
                    minD = min(minD, h.x);
                    if (h.x < 0.001) { hit = true; break; }
                    t += h.x;
                    if (t > 2.0) break;
                }

                float4 clipSurf = UnityObjectToClipPos(float4(ro, 1.0));
                float depthSurf = clipSurf.z / clipSurf.w;
                #if defined(SHADER_API_GLCORE) || defined(SHADER_API_GLES3) || defined(SHADER_API_GLES)
                depthSurf = depthSurf * 0.5 + 0.5;
                #endif

                if (!hit)
                {
                    outDepth = depthSurf;
                    if (minD < _OutlineWidth)
                        return _OutlineColor;
                    discard;
                }

                float3 hp = ro + rd * t;
                float3 n = CalcNormal(hp);

                float4 clip = UnityObjectToClipPos(float4(hp, 1.0));
                float d = clip.z / clip.w;
                #if defined(SHADER_API_GLCORE) || defined(SHADER_API_GLES3) || defined(SHADER_API_GLES)
                d = d * 0.5 + 0.5;
                #endif
                outDepth = d;

                // ----- material colours -----
                float id = h.y;
                fixed3 col = _GroundColor.rgb;

                if (Is(id, 0.0))
                {
                    col = _GroundColor.rgb;
                    if (n.y > 0.5)
                    {
                        float gx = abs(frac(hp.x * 3.0) - 0.5);
                        float gz = abs(frac(hp.z * 3.0) - 0.5);
                        if (gx > 0.485 || gz > 0.485) col *= 0.75;
                    }
                }
                else if (Is(id, 1.0))
                {
                    col = _FenceColor.rgb;
                    float coord = (abs(n.x) > abs(n.z)) ? hp.z : hp.x;
                    if (abs(n.y) < 0.5 && frac(coord * 14.0) < 0.07) col *= 0.7;
                }
                else if (Is(id, 2.0)) col = _PostColor.rgb;
                else if (Is(id, 3.0))
                {
                    col = _BinColor.rgb;
                    if (hp.y < -0.33) col *= 0.8;
                }
                else if (Is(id, 4.0)) col = _BinDark.rgb;
                else if (Is(id, 5.0)) col = _BagColor.rgb;
                else if (Is(id, 7.0))
                {
                    col = _RecycleColor.rgb;
                    if (hp.y > -0.18) col *= 0.8;
                }
                else if (Is(id, 8.0)) col = _PaperColor.rgb;
                else if (Is(id, 9.0)) col = _StinkColor.rgb;
                else if (Is(id, 10.0)) col = _SignColor.rgb;
                else if (Is(id, 11.0)) col = fixed3(0.08, 0.06, 0.06);
                else col = _WheelColor.rgb;

                // ----- toon lighting -----
                float3 L = normalize(mul((float3x3)unity_WorldToObject, normalize(_LightDir.xyz)));
                float ndl = dot(n, L) * 0.5 + 0.5;
                float band = saturate(floor(ndl * _Bands) / (_Bands - 1.0));
                float shadowAmt = Is(id, 9.0) ? _ShadowAmount * 0.3 : _ShadowAmount;
                col *= lerp(1.0 - shadowAmt, 1.0, band);

                // rim light + crease outline
                float ndv = saturate(dot(n, -rd));
                col += step(0.65, 1.0 - ndv) * _RimStrength;
                if (ndv < 0.12) col = _OutlineColor.rgb;

                return fixed4(col, 1.0);
            }
            ENDCG
        }
    }
}