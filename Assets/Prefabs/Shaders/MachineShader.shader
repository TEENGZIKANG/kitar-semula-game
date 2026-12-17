// Toon Paper Recycling Machine - Built-in RP and URP
// Put on a standard Unity Cube (scale 1,1,1). Machine front faces +Z.
// Waste paper rides the INPUT belt on the left (-X) into the machine,
// compressed bales come out on the OUTPUT belt on the right (+X).
// Everything is animated with _Time (belts, paper, bales, gears, smoke, lamp).
Shader "Custom/ToonPaperMachine"
{
    Properties
    {
        _BodyColor     ("Machine body",   Color) = (0.30, 0.65, 0.70, 1)
        _FrameColor    ("Frame / legs",   Color) = (0.95, 0.55, 0.20, 1)
        _MetalColor    ("Rollers / pipe", Color) = (0.62, 0.65, 0.70, 1)
        _BeltColor     ("Belt dark",      Color) = (0.20, 0.21, 0.25, 1)
        _BeltStripe    ("Belt light",     Color) = (0.30, 0.31, 0.36, 1)
        _PaperColor    ("Waste paper",    Color) = (0.96, 0.95, 0.88, 1)
        _BaleColor     ("Paper bale",     Color) = (0.72, 0.55, 0.36, 1)
        _StrapColor    ("Bale strap",     Color) = (0.25, 0.18, 0.12, 1)
        _GearColor     ("Gear",           Color) = (1.00, 0.80, 0.25, 1)
        _SmokeColor    ("Steam",          Color) = (0.93, 0.95, 0.98, 1)
        _OutlineColor  ("Outline",        Color) = (0.12, 0.08, 0.06, 1)
        _OutlineWidth  ("Outline width",  Range(0.002, 0.03)) = 0.01
        _BeltSpeed     ("Belt speed",     Range(0.0, 0.4)) = 0.10
        _GearSpeed     ("Gear speed",     Range(0.0, 4.0)) = 1.2
        _Bands         ("Light bands",    Range(2, 5)) = 3
        _ShadowAmount  ("Shadow darkness", Range(0, 1)) = 0.45
        _RimStrength   ("Rim light",      Range(0, 1)) = 0.2
        _PurchaseDim    ("Unpurchased dimness", Range(0.1, 1)) = 1
        _PurchaseAlpha  ("Unpurchased alpha", Range(0.1, 1)) = 1
        _LightDir      ("Light direction (world)", Vector) = (0.4, 0.8, -0.3, 0)
    }

    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }
        Cull Back
        ZWrite On

        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            fixed4 _BodyColor, _FrameColor, _MetalColor, _BeltColor, _BeltStripe;
            fixed4 _PaperColor, _BaleColor, _StrapColor, _GearColor, _SmokeColor, _OutlineColor;
            float _OutlineWidth, _BeltSpeed, _GearSpeed, _Bands, _ShadowAmount, _RimStrength;
            float _PurchaseDim, _PurchaseAlpha;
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
            // 0 body, 1 frame, 2 belt, 3 metal, 5 paper, 6 bale, 7 strap, 8 gear, 9 lamp, 10 steam

            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            float sdCylZ(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.xy) - r, abs(p.z) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdCylY(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.xz) - r, abs(p.y) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float2 Un(float2 a, float2 b)
            {
                return (a.x < b.x) ? a : b;
            }

            // Repeating objects that slide along +X on a belt.
            // fade = (appearStart, appearEnd, vanishStart, vanishEnd) in x.
            // Objects that are too small are removed completely (no outline specks).
            // clipDir +1 removes everything with x > clipX, -1 removes x < clipX
            // (used so items enter / leave through the machine opening).
            float Moving(float3 p, float period, float3 hs, float beltTop,
                         float sp, float4 fade, float zSpread, float clipX, float clipDir)
            {
                float tm = _Time.y;
                float u = p.x - sp * tm;
                float cell = floor(u / period);
                float cx = (cell + 0.5) * period + sp * tm;
                float k = smoothstep(fade.x, fade.y, cx) * (1.0 - smoothstep(fade.z, fade.w, cx));
                if (k < 0.3) return 1.0;
                float hsh = frac(sin(cell * 12.9898) * 43758.5453);
                float3 c = float3(cx, beltTop + hs.y * k, (hsh - 0.5) * 2.0 * zSpread);
                float d = sdRoundBox(p - c, hs * k, 0.004 * k) * 0.8;
                return max(d, clipDir * (p.x - clipX));
            }

            float2 Map(float3 p)
            {
                float tm = _Time.y;
                float3 ap = float3(abs(p.x), p.y, abs(p.z)); // mirrored space (both belts)

                // ----- machine body with a tunnel the belts run through -----
                float body = sdRoundBox(p - float3(0, -0.02, 0), float3(0.18, 0.20, 0.26), 0.03);
                float tunnel = sdRoundBox(p - float3(0, -0.10, 0), float3(0.50, 0.05, 0.10), 0.0);
                float2 res = float2(max(body, -tunnel), 0.0);

                // legs under the body
                float legs = sdRoundBox(ap - float3(0.13, -0.345, 0.20), float3(0.03, 0.125, 0.03), 0.008);
                res = Un(res, float2(legs, 1.0));

                // hopper on top
                float hopper = sdRoundBox(p - float3(-0.06, 0.23, 0), float3(0.10, 0.05, 0.18), 0.02);
                res = Un(res, float2(hopper, 1.0));

                // chimney
                float chim = sdCylY(p - float3(0.12, 0.24, -0.12), 0.03, 0.06);
                res = Un(res, float2(chim, 3.0));

                // blinking lamp
                float lamp = length(p - float3(0.13, 0.20, 0.18)) - 0.022;
                res = Un(res, float2(lamp, 9.0));

                // ----- belts (mirrored: left = input, right = output) -----
                float belt = sdRoundBox(ap - float3(0.3175, -0.172, 0.0), float3(0.1375, 0.012, 0.12), 0.008);
                res = Un(res, float2(belt, 2.0));

                float rail = sdRoundBox(ap - float3(0.3175, -0.152, 0.13), float3(0.1375, 0.02, 0.01), 0.005);
                res = Un(res, float2(rail, 1.0));

                float roller = sdCylZ(ap - float3(0.455, -0.185, 0.0), 0.035, 0.13);
                res = Un(res, float2(roller, 3.0));

                float beltLegs = sdRoundBox(ap - float3(0.40, -0.33, 0.12), float3(0.012, 0.14, 0.012), 0.004);
                res = Un(res, float2(beltLegs, 1.0));

                // ----- waste paper on the input belt (left) -----
                float paper = Moving(p, 0.10, float3(0.035, 0.012, 0.05), -0.16,
                                     _BeltSpeed, float4(-0.46, -0.40, 10.0, 11.0), 0.035, -0.18, 1.0);
                res = Un(res, float2(paper, 5.0));

                // ----- bales on the output belt (right) -----
                float baleBox = Moving(p, 0.14, float3(0.045, 0.040, 0.06), -0.16,
                                       _BeltSpeed, float4(-11.0, -10.0, 0.40, 0.46), 0.0, 0.18, -1.0);
                res = Un(res, float2(baleBox, 6.0));

                // strap: thin slightly larger band around the middle of each bale
                {
                    float period = 0.14;
                    float u = p.x - _BeltSpeed * tm;
                    float cell = floor(u / period);
                    float cx = (cell + 0.5) * period + _BeltSpeed * tm;
                    float k = 1.0 - smoothstep(0.40, 0.46, cx);
                    if (k >= 0.3)
                    {
                        float3 c = float3(cx, -0.16 + 0.040 * k, 0.0);
                        float strap = sdRoundBox(p - c, float3(0.009, 0.044, 0.064) * k, 0.002 * k) * 0.8;
                        strap = max(strap, 0.18 - p.x);
                        res = Un(res, float2(strap, 7.0));
                    }
                }

                // ----- spinning gears on the front panel -----
                {
                    float3 g = p - float3(0.0, 0.02, 0.28);
                    float a = atan2(g.y, g.x);
                    float tooth = step(0.0, sin(8.0 * (a - tm * _GearSpeed)));
                    float r = 0.075 + 0.02 * tooth;
                    float gear = max(length(g.xy) - r, abs(g.z) - 0.03) * 0.7;
                    res = Un(res, float2(gear, 8.0));

                    float3 g2 = p - float3(0.10, -0.115, 0.28);
                    float a2 = atan2(g2.y, g2.x);
                    float tooth2 = step(0.0, sin(6.0 * (a2 + tm * _GearSpeed * 1.6)));
                    float r2 = 0.032 + 0.014 * tooth2;
                    float gear2 = max(length(g2.xy) - r2, abs(g2.z) - 0.03) * 0.7;
                    res = Un(res, float2(gear2, 8.0));
                }

                // ----- rising steam puffs -----
                for (int i = 0; i < 3; i++)
                {
                    float f = frac(tm * 0.25 + i / 3.0);
                    float3 c = float3(0.12 + 0.05 * f, 0.30 + 0.17 * f, -0.12);
                    float r = 0.012 + 0.025 * sin(f * 3.14159);
                    float puff = length(p - c) - r;
                    res = Un(res, float2(puff, 10.0));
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
                fixed3 col = _BodyColor.rgb;
                if (Is(id, 0.0))
                {
                    col = _BodyColor.rgb;
                    if (hp.y > 0.12) col = _FrameColor.rgb; // orange band on top of the body
                }
                else if (Is(id, 1.0)) col = _FrameColor.rgb;
                else if (Is(id, 2.0))
                {
                    // animated belt stripes (move with the belt)
                    float stripe = step(0.5, frac((hp.x - _BeltSpeed * _Time.y) * 16.0));
                    col = lerp(_BeltColor.rgb, _BeltStripe.rgb, stripe);
                }
                else if (Is(id, 3.0)) col = _MetalColor.rgb;
                else if (Is(id, 5.0)) col = _PaperColor.rgb;
                else if (Is(id, 6.0)) col = _BaleColor.rgb;
                else if (Is(id, 7.0)) col = _StrapColor.rgb;
                else if (Is(id, 8.0)) col = _GearColor.rgb;
                else if (Is(id, 9.0))
                {
                    float on = step(0.25, frac(_Time.y * 0.8));
                    col = lerp(fixed3(0.9, 0.2, 0.2), fixed3(0.3, 0.95, 0.4), on);
                }
                else col = _SmokeColor.rgb;

                // ----- toon lighting -----
                float3 L = normalize(mul((float3x3)unity_WorldToObject, normalize(_LightDir.xyz)));
                float ndl = dot(n, L) * 0.5 + 0.5;
                float band = saturate(floor(ndl * _Bands) / (_Bands - 1.0));
                float shadowAmt = Is(id, 10.0) ? _ShadowAmount * 0.4 : _ShadowAmount;
                col *= lerp(1.0 - shadowAmt, 1.0, band);

                // rim light + crease outline
                float ndv = saturate(dot(n, -rd));
                col += step(0.65, 1.0 - ndv) * _RimStrength;
                if (ndv < 0.12) col = _OutlineColor.rgb;

                return fixed4(col * _PurchaseDim, _PurchaseAlpha);
            }
            ENDCG
        }
    }
}