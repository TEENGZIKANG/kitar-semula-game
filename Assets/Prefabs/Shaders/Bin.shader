// Toon Recycle Bin - Built-in RP and URP, no animation
// Put on a standard Unity Cube (scale 1,1,1). Bin front (with the recycle emblem) faces +Z.
// Change the bin colour from the Material Inspector, or from code:
//   renderer.material.SetColor("_BodyColor", Color.blue);
Shader "Custom/ToonRecycleBin"
{
    Properties
    {
        _BodyColor    ("Body colour",    Color) = (0.25, 0.50, 0.85, 1)
        _LidColor     ("Lid colour",     Color) = (0.18, 0.38, 0.70, 1)
        _StripeColor  ("Stripe colour",  Color) = (0.95, 0.95, 0.92, 1)
        _EmblemColor  ("Emblem colour",  Color) = (0.95, 0.95, 0.92, 1)
        _WheelColor   ("Wheels / slot",  Color) = (0.15, 0.15, 0.17, 1)
        _OutlineColor ("Outline",        Color) = (0.12, 0.08, 0.06, 1)
        _OutlineWidth ("Outline width",  Range(0.002, 0.03)) = 0.01
        _Bands        ("Light bands",    Range(2, 5)) = 3
        _ShadowAmount ("Shadow darkness", Range(0, 1)) = 0.45
        _RimStrength  ("Rim light",      Range(0, 1)) = 0.2
        _LightDir     ("Light direction (world)", Vector) = (0.4, 0.8, -0.3, 0)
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

            fixed4 _BodyColor, _LidColor, _StripeColor, _EmblemColor, _WheelColor, _OutlineColor;
            float _OutlineWidth, _Bands, _ShadowAmount, _RimStrength;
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

            // Material ids: 0 body, 1 lid + handle, 2 wheels / feet, 3 slot, 4 emblem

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

            float2 Un(float2 a, float2 b)
            {
                return (a.x < b.x) ? a : b;
            }

            float2 Map(float3 p)
            {
                // ----- tapered body (wider at the top) -----
                float k = saturate((p.y + 0.36) / 0.66);
                float w = lerp(0.20, 0.25, k);
                float s = 0.25 / w;
                float body = sdRoundBox(float3(p.x * s, p.y + 0.03, p.z * s),
                                        float3(0.25, 0.33, 0.25), 0.03) * 0.8;
                float2 res = float2(body, 0.0);

                // ----- lid with overhang -----
                float lid = sdRoundBox(p - float3(0, 0.325, 0), float3(0.28, 0.027, 0.28), 0.015);
                res = Un(res, float2(lid, 1.0));

                // ----- handle on the back of the lid -----
                float bar = sdRoundBox(p - float3(0, 0.40, -0.18), float3(0.09, 0.015, 0.02), 0.012);
                res = Un(res, float2(bar, 1.0));
                float posts = sdRoundBox(float3(abs(p.x) - 0.07, p.y - 0.375, p.z + 0.18),
                                         float3(0.015, 0.025, 0.02), 0.008);
                res = Un(res, float2(posts, 1.0));

                // ----- paper slot on the lid -----
                float slot = sdRoundBox(p - float3(0, 0.352, 0.10), float3(0.14, 0.004, 0.025), 0.003);
                res = Un(res, float2(slot, 3.0));

                // ----- wheels (back) and feet (front) -----
                float wheels = sdCylX(float3(abs(p.x) - 0.20, p.y + 0.41, p.z + 0.15), 0.045, 0.018);
                res = Un(res, float2(wheels, 2.0));
                float feet = sdRoundBox(float3(abs(p.x) - 0.15, p.y + 0.4075, p.z - 0.15),
                                        float3(0.03, 0.0475, 0.03), 0.008);
                res = Un(res, float2(feet, 2.0));

                // ----- recycle emblem on the front: ring with three gaps -----
                {
                    float3 g = p - float3(0.0, 0.0, 0.228);
                    float r2 = length(g.xy);
                    float a = atan2(g.y, g.x);
                    float seg = frac(a * 0.477465);
                    float ring = abs(r2 - 0.075) - 0.011;
                    ring += step(0.82, seg) * 0.05;
                    float emblem = max(ring, abs(g.z) - 0.008) * 0.7;
                    res = Un(res, float2(emblem, 4.0));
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

                for (int s = 0; s < 72; s++)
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

                // ----- material colours (all from properties) -----
                float id = h.y;
                fixed3 col = _BodyColor.rgb;
                if (Is(id, 0.0))
                {
                    col = _BodyColor.rgb;
                    // horizontal stripe band around the body
                    if (hp.y > -0.30 && hp.y < -0.25) col = _StripeColor.rgb;
                }
                else if (Is(id, 1.0)) col = _LidColor.rgb;
                else if (Is(id, 2.0) || Is(id, 3.0)) col = _WheelColor.rgb;
                else col = _EmblemColor.rgb;

                // ----- toon lighting -----
                float3 L = normalize(mul((float3x3)unity_WorldToObject, normalize(_LightDir.xyz)));
                float ndl = dot(n, L) * 0.5 + 0.5;
                float band = saturate(floor(ndl * _Bands) / (_Bands - 1.0));
                col *= lerp(1.0 - _ShadowAmount, 1.0, band);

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