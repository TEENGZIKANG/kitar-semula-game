Shader "Recycle/AluminiumCan"
{
    Properties
    {
        _MetalColor("Metal color", Color) = (0.82, 0.84, 0.88, 1)
        _BandColor("Printed color", Color) = (0.85, 0.12, 0.12, 1)
        _LogoColor("Logo / stripe color", Color) = (1, 1, 1, 1)
        _Radius("Mesh radius (object units)", Float) = 0.5
        _HalfHeight("Mesh half height (object units)", Float) = 1.0
        _BandBottom("Label bottom", Range(0, 1)) = 0.14
        _BandTop("Label top", Range(0, 1)) = 0.86
        _Metalness("Metalness", Range(0, 1)) = 0.9
        _Smoothness("Smoothness", Range(0, 1)) = 0.88
        _SpunLines("Spun-metal lines", Range(0, 1)) = 0.3
        _LineFreq("Line frequency", Range(20, 400)) = 160
        _Dents("Dents", Range(0, 1)) = 0.25
        _Wear("Print wear", Range(0, 1)) = 0.12
        _Wrap("Light wrap", Range(0, 1)) = 0.2
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" "RenderPipeline"="UniversalPipeline" }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

        // Shadow-caster globals supplied by URP. These are not declared by
        // Core.hlsl / Lighting.hlsl in every URP version.
        float3 _LightDirection;
        float3 _LightPosition;

        CBUFFER_START(UnityPerMaterial)
            half4 _MetalColor;
            half4 _BandColor;
            half4 _LogoColor;
            float _Radius;
            float _HalfHeight;
            float _BandBottom;
            float _BandTop;
            float _Metalness;
            float _Smoothness;
            float _SpunLines;
            float _LineFreq;
            float _Dents;
            float _Wear;
            float _Wrap;
        CBUFFER_END

        static const float CAN_TAU = 6.2831853;

        // ---------------- structs ----------------
        struct Attributes
        {
            float4 positionOS : POSITION;
            float3 normalOS   : NORMAL;
        };

        struct Varyings
        {
            float4 positionCS : SV_POSITION;
            float3 positionWS : TEXCOORD0;
            float3 positionOS : TEXCOORD1;
            float3 normalOS   : TEXCOORD2;
            float3 normalWS   : TEXCOORD3;
        };

        struct LightTerms
        {
            half3 diffuse;
            half3 specular;
        };

        Varyings Vert(Attributes v)
        {
            Varyings o;
            o.positionWS = TransformObjectToWorld(v.positionOS.xyz);
            o.positionCS = TransformWorldToHClip(o.positionWS);
            o.positionOS = v.positionOS.xyz;
            o.normalOS   = v.normalOS;
            o.normalWS   = TransformObjectToWorldNormal(v.normalOS);
            return o;
        }

        // ---------------- shadow caster ----------------
        struct ShadowVaryings { float4 positionCS : SV_POSITION; };

        ShadowVaryings ShadowVert(Attributes v)
        {
            ShadowVaryings o;
            float3 posWS = TransformObjectToWorld(v.positionOS.xyz);
            float3 nWS   = TransformObjectToWorldNormal(v.normalOS);
            #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                float3 lightDir = normalize(_LightPosition - posWS);
            #else
                float3 lightDir = _LightDirection;
            #endif
            float4 cs = TransformWorldToHClip(ApplyShadowBias(posWS, nWS, lightDir));
            #if UNITY_REVERSED_Z
                cs.z = min(cs.z, UNITY_NEAR_CLIP_VALUE * cs.w);
            #else
                cs.z = max(cs.z, UNITY_NEAR_CLIP_VALUE * cs.w);
            #endif
            o.positionCS = cs;
            return o;
        }
        half4 ShadowFrag(ShadowVaryings i) : SV_Target { return 0; }

        // ---------------- depth only ----------------
        struct DepthVaryings { float4 positionCS : SV_POSITION; };

        DepthVaryings DepthVert(Attributes v)
        {
            DepthVaryings o;
            o.positionCS = TransformObjectToHClip(v.positionOS.xyz);
            return o;
        }
        half4 DepthFrag(DepthVaryings i) : SV_Target { return 0; }

        // ---------------- helpers ----------------
        float Hash21(float2 p)
        {
            p = frac(p * float2(123.34, 456.21));
            p += dot(p, p + 45.32);
            return frac(p.x * p.y);
        }

        float Noise2(float2 p)
        {
            float2 i = floor(p);
            float2 f = frac(p);
            float a = Hash21(i);
            float b = Hash21(i + float2(1, 0));
            float c = Hash21(i + float2(0, 1));
            float d = Hash21(i + float2(1, 1));
            float2 u = f * f * (3.0 - 2.0 * f);
            return lerp(lerp(a, b, u.x), lerp(c, d, u.x), u.y);
        }

        float SdRoundBox(float2 p, float2 b, float r)
        {
            float2 q = abs(p) - b + r;
            return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
        }

        float Bump(float x, float c, float w)  { float t = (x - c) / w; return exp(-t * t); }
        float BumpD(float x, float c, float w) { float t = (x - c) / w; return -2.0 * t / w * exp(-t * t); }

        // vertical strip light seen in the reflection (great on cylinders)
        float StripLight(float3 r, float azimuth, float width)
        {
            float az = atan2(r.z, r.x);
            float da = abs(frac((az - azimuth) / CAN_TAU + 0.5) - 0.5) * CAN_TAU;
            float h = smoothstep(-0.35, 0.05, r.y) * (1.0 - smoothstep(0.65, 0.95, r.y));
            return (1.0 - smoothstep(width, width * 1.7, da)) * h;
        }

        half3 FakeEnv(float3 dir, half3 topCol, half3 horizonCol, half3 bottomCol)
        {
            // Build a stable environment gradient. smoothstep edges must be ascending.
            float y = dir.y;
            half3 up = lerp(horizonCol, topCol, smoothstep(0.0, 0.8, y));
            half3 down = lerp(horizonCol, bottomCol, 1.0 - smoothstep(-0.6, 0.0, y));
            return (y >= 0.0) ? up : down;
        }

        half3 SoftBox(float3 dir, float3 center, float size)
        {
            float d = dot(normalize(dir), center);
            float k = smoothstep(1.0 - size, 1.0 - size * 0.35, d);
            return half3(k, k, k);
        }

        LightTerms EvalLight(float3 posWS, float3 n, float3 v, float smoothness, float wrap)
        {
            LightTerms t;
            Light l = GetMainLight(TransformWorldToShadowCoord(posWS));
            half atten = l.distanceAttenuation * l.shadowAttenuation;

            float ndl = dot(n, l.direction);
            float wrapped = saturate((ndl + wrap) / (1.0 + wrap));
            half3 ambient = SampleSH(n) * 0.5;
            t.diffuse = l.color * wrapped * atten + ambient;

            float3 h = normalize(l.direction + v);
            float shin = exp2(10.0 * smoothness + 1.0);
            float spec = pow(saturate(dot(n, h)), shin) * (shin + 8.0) / 25.0;
            t.specular = l.color * spec * atten * saturate(ndl * 4.0);
            return t;
        }
        ENDHLSL

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }
            Cull Back
            ZWrite On

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH

            half4 Frag(Varyings i) : SV_Target
            {
                float3 p = i.positionOS;
                float R = max(_Radius, 1e-4);
                float HH = max(_HalfHeight, 1e-4);

                float v = saturate(p.y / (2.0 * HH) + 0.5);       // 0 bottom .. 1 top
                float H = 2.0 * HH / R;                           // height in radius units
                float sy = (v - 0.5) * H;                         // vertical, radius units
                float ang = atan2(p.z, p.x);                      // around the can
                float rn = length(p.xz) / R;                      // 0 centre .. 1 rim

                float3 nObj = normalize(i.normalOS);
                half isCap = step(0.5, abs(nObj.y));
                half isTop = isCap * step(0.0, nObj.y);
                half isBot = isCap - isTop;
                half isSide = 1.0 - isCap;

                float3 upWS  = normalize(TransformObjectToWorldDir(float3(0, 1, 0)));
                float3 rgtWS = normalize(TransformObjectToWorldDir(float3(1, 0, 0)));
                float3 fwdWS = normalize(TransformObjectToWorldDir(float3(0, 0, 1)));
                float3 radWS = normalize(TransformObjectToWorldDir(normalize(float3(p.x, 0, p.z) + float3(1e-5, 0, 0))));
                float3 nBase = normalize(i.normalWS);

                // ---------- side profile: beads + neck groove near both ends ----------
                float e = H * 0.5 - abs(sy);                      // distance from nearest end
                float sgn = sy >= 0 ? 1.0 : -1.0;
                float dfde = 0.012 * (BumpD(e, 0.07, 0.05) - 0.8 * BumpD(e, 0.22, 0.06));
                float lines = Noise2(float2(sy * _LineFreq * 0.5, 1.7)) - 0.5;
                float3 nSide = normalize(nBase + upWS * (sgn * dfde * 6.0 + lines * _SpunLines * 0.5));

                // ---------- cap profile: rolled seam, countersink, stiffening ring ----------
                float dfdr = 0.35 * BumpD(rn, 0.95, 0.035)
                           - 0.30 * BumpD(rn, 0.84, 0.04)
                           + 0.12 * BumpD(rn, 0.62, 0.05);
                float ring = Noise2(float2(rn * _LineFreq * 0.6, 4.1)) - 0.5;
                float domeTilt = rn * 0.25;                       // concave bottom
                float3 nTop = normalize(nBase - radWS * (dfdr * 0.05 + ring * _SpunLines * 0.2));
                float3 nBot = normalize(nBase + radWS * (domeTilt + dfdr * 0.03));
                float3 nCap = isTop > 0.5 ? nTop : nBot;

                float3 nWS = normalize(isCap > 0.5 ? nCap : nSide);

                // ---------- dents ----------
                float3 T = isCap > 0.5 ? rgtWS : normalize(cross(upWS, nBase));
                float3 B = isCap > 0.5 ? fwdWS : upWS;
                float2 dp = float2(ang * 1.6, sy * 1.2) + (isCap > 0.5 ? p.xz * 3.0 : 0.0);
                float n0 = Noise2(dp);
                float gx = Noise2(dp + float2(0.15, 0)) - n0;
                float gy = Noise2(dp + float2(0, 0.15)) - n0;
                nWS = normalize(nWS + (T * gx + B * gy) * _Dents * 1.6);

                float3 vWS = GetWorldSpaceNormalizeViewDir(i.positionWS);
                float3 refl = reflect(-vWS, nWS);

                // ---------- studio environment ----------
                half3 env = FakeEnv(refl, half3(1.0, 1.0, 1.0), half3(0.7, 0.74, 0.8), half3(0.12, 0.12, 0.14));
                env += StripLight(refl, 0.9, 0.16) * 1.6;
                env += StripLight(refl, -2.2, 0.22) * 1.1;
                env += StripLight(refl, 3.14159, 0.10) * 0.8;
                env += SoftBox(refl, normalize(float3(-0.3, 0.8, 0.4)), 0.18) * 1.0;

                LightTerms L = EvalLight(i.positionWS, nWS, vWS, _Smoothness, _Wrap);
                half fr = pow(1.0 - saturate(dot(nWS, vWS)), 3.0);

                half3 metal = _MetalColor.rgb;
                half3 metalCol = metal * env * (_Metalness + fr * 0.3)
                               + L.diffuse * metal * (1.0 - _Metalness) * 0.6
                               + L.specular * metal * 1.5;

                // darkening towards the ends of the body
                half endAO = lerp(0.7, 1.0, smoothstep(0.0, 0.12, e));
                metalCol *= lerp(1.0, endAO, isSide);

                // ---------- printed label ----------
                half band = isSide * smoothstep(_BandBottom - 0.004, _BandBottom + 0.004, v)
                                   * (1.0 - smoothstep(_BandTop - 0.004, _BandTop + 0.004, v));
                float yb = (_BandBottom - 0.5) * H;
                float yt = (_BandTop - 0.5) * H;
                float ym = (yb + yt) * 0.5;

                half stripe = (1.0 - smoothstep(0.03, 0.06, abs(sy - (yb + 0.18))))
                            + (1.0 - smoothstep(0.03, 0.06, abs(sy - (yt - 0.18))))
                            + 0.6 * (1.0 - smoothstep(0.012, 0.025, abs(sy - (yb + 0.32))))
                            + 0.6 * (1.0 - smoothstep(0.012, 0.025, abs(sy - (yt - 0.32))));

                // three repeats of the logo around the can, seamless
                float lx = (frac(ang / CAN_TAU * 3.0 + 0.5) - 0.5) * (CAN_TAU / 3.0);
                float2 lp = float2(lx, sy - ym);
                float lr = length(lp);
                half disc = 1.0 - smoothstep(0.55, 0.58, lr);
                float seg = frac(atan2(lp.y, lp.x) / CAN_TAU * 3.0);
                half arcMask = smoothstep(0.08, 0.12, seg) * (1.0 - smoothstep(0.80, 0.84, seg));
                half arcs = arcMask * (1.0 - smoothstep(0.05, 0.08, abs(lr - 0.36)));
                half outerRing = 1.0 - smoothstep(0.015, 0.03, abs(lr - 0.68));

                // fake text lines under and over the logo
                float tc = floor(lx * 7.0);
                float tw = 0.35 + 0.5 * Noise2(float2(tc, 3.3));
                half textX = step(frac(lx * 7.0), tw) * step(abs(lx), 0.95);
                half text = textX * ((1.0 - smoothstep(0.03, 0.05, abs(sy - (ym - 0.95))))
                                   + 0.6 * (1.0 - smoothstep(0.02, 0.035, abs(sy - (ym + 0.95)))));

                float bandRange = max(_BandTop - _BandBottom, 1e-4);
                half3 paint = _BandColor.rgb * lerp(0.78, 1.08, saturate((v - _BandBottom) / bandRange));
                paint = lerp(paint, _LogoColor.rgb, saturate(stripe + disc + outerRing + text));
                paint = lerp(paint, _BandColor.rgb * 0.9, arcs);

                float wearN = Noise2(float2(ang * 4.0, sy * 3.0)) * 0.6 + Noise2(float2(ang * 14.0, sy * 12.0)) * 0.4;
                half wear = smoothstep(0.78, 0.95, wearN) * _Wear;
                paint = lerp(paint, metal * 0.9, wear);

                half3 bandCol = paint * (L.diffuse * 0.85 + 0.12) + env * 0.22 * (0.4 + fr) + L.specular * 0.7;
                bandCol = lerp(bandCol, metalCol, wear);
                half3 col = lerp(metalCol, bandCol, band);

                // ---------- top lid ----------
                float2 q = p.xz / R;                              // -1..1 on the lid
                half groove = 1.0 - Bump(rn, 0.84, 0.05) * 0.35;
                half3 lidCol = metalCol * 1.05 * groove;

                float scoreSd = SdRoundBox(q - float2(0.0, 0.34), float2(0.30, 0.22), 0.20);
                half score = 1.0 - smoothstep(0.01, 0.025, abs(scoreSd));
                lidCol *= 1.0 - score * 0.45;
                lidCol *= 1.0 - (1.0 - smoothstep(-0.015, 0.0, scoreSd)) * 0.06;

                float tabSd = SdRoundBox(q, float2(0.17, 0.42), 0.15);
                half tab = 1.0 - smoothstep(0.0, 0.02, tabSd);
                half tabEdge = (1.0 - smoothstep(0.0, 0.05, -tabSd)) * tab;
                float holeSd = SdRoundBox(q - float2(0.0, 0.28), float2(0.09, 0.10), 0.07);
                half hole = 1.0 - smoothstep(0.0, 0.02, holeSd);
                float rivetD = length(q - float2(0.0, -0.17));
                half rivet = 1.0 - smoothstep(0.07, 0.085, rivetD);
                half rivetRing = 1.0 - smoothstep(0.01, 0.025, abs(rivetD - 0.11));

                float shSd = SdRoundBox(q - float2(0.04, -0.04), float2(0.17, 0.42), 0.15);
                half tabShadow = (1.0 - smoothstep(0.0, 0.10, shSd)) * (1.0 - tab);
                lidCol *= 1.0 - tabShadow * 0.5;

                half3 tabCol = metalCol * 1.15 + tabEdge * 0.22 + 0.02;
                tabCol *= 1.0 - rivetRing * 0.25;
                tabCol = lerp(tabCol, metalCol * 0.65, rivet);
                half3 topCol = lerp(lidCol, tabCol, tab * (1.0 - hole));

                // ---------- bottom ----------
                half bottomRing = 1.0 - smoothstep(0.02, 0.05, abs(rn - 0.72));
                half3 bottomCol = metalCol * (1.0 - bottomRing * 0.3);

                col = lerp(col, topCol, isTop);
                col = lerp(col, bottomCol, isBot);

                return half4(col, 1);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Back

            HLSLPROGRAM
            #pragma vertex ShadowVert
            #pragma fragment ShadowFrag
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode"="DepthOnly" }
            ZWrite On
            ColorMask R
            Cull Back

            HLSLPROGRAM
            #pragma vertex DepthVert
            #pragma fragment DepthFrag
            ENDHLSL
        }
    }
}
