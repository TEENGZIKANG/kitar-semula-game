// Recycle Revival - stylized reclaimed factory shop counter
// SDF/raymarched inside a standard Unity Cube (scale 1,1,1).
// Front of the counter faces local +Z. Built-in RP compatible.

Shader "Custom/RecycleRevivalShopCounter"
{
    Properties
    {
        _BodyColor     ("Aged Teal Body",       Color) = (0.30, 0.48, 0.43, 1)
        _PanelColor    ("Dark Recessed Panels", Color) = (0.19, 0.32, 0.29, 1)
        _TopColor      ("Reclaimed Timber Top", Color) = (0.48, 0.34, 0.22, 1)
        _TrimColor     ("Worn Brass Trim",      Color) = (0.83, 0.57, 0.20, 1)
        _RegisterColor ("Register Housing",    Color) = (0.20, 0.25, 0.24, 1)
        _ScreenColor   ("Register Screen",     Color) = (0.42, 0.72, 0.55, 1)
        _JarColor      ("Collection Jar",      Color) = (0.91, 0.68, 0.27, 1)
        _OutlineColor  ("Deep Outline",        Color) = (0.075, 0.095, 0.085, 1)

        _OutlineWidth  ("Outline Width",       Range(0.002, 0.04)) = 0.014
        _Bands         ("Light Bands",         Range(2, 5)) = 3
        _ShadowAmount  ("Shadow Darkness",     Range(0, 1)) = 0.42
        _RimStrength   ("Warm Rim Light",      Range(0, 1)) = 0.12
        _LightDir      ("Light Direction (World)", Vector) = (0.4, 0.8, -0.3, 0)

        _WearStrength  ("Paint Wear Strength", Range(0, 0.35)) = 0.10
        _WearScale     ("Paint Wear Scale",    Range(8, 80)) = 32
        _PurchaseDim  ("Unpurchased Dimness", Range(0.1, 1)) = 1
        _PurchaseAlpha ("Unpurchased Alpha", Range(0.1, 1)) = 1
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

            fixed4 _BodyColor, _PanelColor, _TopColor, _TrimColor;
            fixed4 _RegisterColor, _ScreenColor, _JarColor, _OutlineColor;
            float _OutlineWidth, _Bands, _ShadowAmount, _RimStrength;
            float4 _LightDir;
            float _WearStrength, _WearScale, _PurchaseDim, _PurchaseAlpha;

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

            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            float hash31(float3 p)
            {
                p = frac(p * 0.1031);
                p += dot(p, p.yzx + 33.33);
                return frac((p.x + p.y) * p.z);
            }

            // Material IDs:
            // 0 body, 1 timber top, 2 inset panel, 3 register body,
            // 4 collection jar, 5 brass trim, 6 screen
            float2 Map(float3 p)
            {
                float body = sdRoundBox(p - float3(0, -0.12, 0), float3(0.44, 0.26, 0.30), 0.035);

                // Three recessed front panels.
                float3 q = p - float3(0, -0.12, 0.30);
                q.x -= clamp(floor(q.x / 0.30 + 0.5), -1.0, 1.0) * 0.30;
                float panel = sdRoundBox(q, float3(0.115, 0.17, 0.018), 0.012);

                float2 res = float2(max(body, -panel), 0.0);
                if (panel < 0.02 && p.z > 0.25) res.y = 2.0;

                // Reclaimed timber counter slab.
                float top = sdRoundBox(p - float3(0, 0.17, 0.02), float3(0.48, 0.04, 0.36), 0.025);
                if (top < res.x) res = float2(top, 1.0);

                // Thin brass-coloured front trim just below the top.
                float trim = sdRoundBox(p - float3(0, 0.105, 0.306), float3(0.435, 0.012, 0.008), 0.004);
                if (trim < res.x) res = float2(trim, 5.0);

                // Compact register with a visible green screen.
                float reg = sdRoundBox(p - float3(-0.27, 0.27, 0.0), float3(0.10, 0.07, 0.08), 0.018);
                if (reg < res.x) res = float2(reg, 3.0);

                float screen = sdRoundBox(p - float3(-0.27, 0.285, 0.081), float3(0.068, 0.032, 0.006), 0.008);
                if (screen < res.x) res = float2(screen, 6.0);

                // Small amber collection jar on the counter.
                float jar = length(p - float3(0.28, 0.27, 0.0)) - 0.075;
                if (jar < res.x) res = float2(jar, 4.0);

                return res;
            }

            float3 CalcNormal(float3 p)
            {
                float e = 0.002;
                float3 n;
                n.x = Map(p + float3(e,0,0)).x - Map(p - float3(e,0,0)).x;
                n.y = Map(p + float3(0,e,0)).x - Map(p - float3(0,e,0)).x;
                n.z = Map(p + float3(0,0,e)).x - Map(p - float3(0,0,e)).x;
                return normalize(n);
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

                [loop]
                for (int s = 0; s < 80; s++)
                {
                    float3 pp = ro + rd * t;
                    h = Map(pp);
                    minD = min(minD, h.x);
                    if (h.x < 0.001) { hit = true; break; }
                    t += max(h.x * 0.9, 0.0005);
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
                        return fixed4(_OutlineColor.rgb * _PurchaseDim, _PurchaseAlpha);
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

                fixed3 col = _BodyColor.rgb;
                if (h.y > 0.5 && h.y < 1.5) col = _TopColor.rgb;
                else if (h.y > 1.5 && h.y < 2.5) col = _PanelColor.rgb;
                else if (h.y > 2.5 && h.y < 3.5) col = _RegisterColor.rgb;
                else if (h.y > 3.5 && h.y < 4.5) col = _JarColor.rgb;
                else if (h.y > 4.5 && h.y < 5.5) col = _TrimColor.rgb;
                else if (h.y > 5.5) col = _ScreenColor.rgb;

                // Subtle worn-paint variation on the body and inset panels.
                if (h.y < 2.5)
                {
                    float wear = hash31(floor(hp * _WearScale));
                    float wornMask = step(1.0 - _WearStrength, wear);
                    col = lerp(col, col * 0.68, wornMask * 0.55);
                }

                float3 L = normalize(mul((float3x3)unity_WorldToObject, normalize(_LightDir.xyz)));
                float ndl = dot(n, L) * 0.5 + 0.5;
                float band = saturate(floor(ndl * _Bands) / max(_Bands - 1.0, 1.0));
                col *= lerp(1.0 - _ShadowAmount, 1.0, band);

                float ndv = saturate(dot(n, -rd));
                col += fixed3(0.82, 0.72, 0.52) * (step(0.65, 1.0 - ndv) * _RimStrength);

                if (ndv < 0.12) col = _OutlineColor.rgb;

                return fixed4(col * _PurchaseDim, _PurchaseAlpha);
            }
            ENDCG
        }
    }
}
