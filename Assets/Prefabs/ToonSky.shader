// Toon Sky - stylised skybox material (companion to the toon factory / hills shaders).
// Built-in RP and URP. Assign it in Window > Rendering > Lighting > Environment > Skybox Material,
// and set the Camera's Clear Flags to Skybox.
//   * banded toon gradient (zenith / mid / horizon) with a soft horizon haze
//   * toon sun (disc, rim, stepped halo); optionally follows the scene's Directional Light
//   * two layers of puffy cartoon clouds with stepped, sun-facing highlights
//   * CLOUD SEA below the horizon - ideal for a top-down / isometric map that floats in the sky,
//     because that is the part of the background your camera actually sees
//   * day -> night slider: night palette, stars, crescent moon, dimmed clouds
Shader "Custom/ToonSky"
{
    Properties
    {
        [Header(Sky Gradient)]
        _ZenithColor  ("Zenith",  Color) = (0.28, 0.55, 0.92, 1)
        _MidColor     ("Mid",     Color) = (0.55, 0.78, 0.98, 1)
        _HorizonColor ("Horizon", Color) = (0.86, 0.95, 1.00, 1)
        _BelowColor   ("Below horizon (deep)", Color) = (0.40, 0.58, 0.88, 1)
        _GradientPower ("Gradient power", Range(0.3, 2)) = 0.7
        _Bands        ("Toon bands (0 = smooth)", Range(0, 12)) = 6
        _BandSoftness ("Band edge softness", Range(0.005, 0.5)) = 0.12
        _HazeStrength ("Horizon haze", Range(0, 1)) = 0.6
        _HazeHeight   ("Haze height", Range(0.02, 0.6)) = 0.25
        _Rotation     ("Rotation (degrees)", Range(0, 360)) = 0

        [Header(Sun)]
        [Toggle] _UseSceneLight ("Follow scene Directional Light", Float) = 1
        _SunYaw       ("Sun yaw (degrees)",   Range(0, 360)) = 127
        _SunPitch     ("Sun pitch (degrees)", Range(-10, 90)) = 58
        _SunColor     ("Sun color", Color) = (1.0, 0.95, 0.70, 1)
        _SunSize      ("Sun size (radians)", Range(0.005, 0.12)) = 0.035
        _SunHalo      ("Sun halo", Range(0, 1)) = 0.5

        [Header(Clouds)]
        [Toggle] _Clouds ("Clouds", Float) = 1
        _CloudColor      ("Cloud color",  Color) = (1, 1, 1, 1)
        _CloudShadeColor ("Cloud shade",  Color) = (0.72, 0.80, 0.95, 1)
        _CloudCoverage   ("Coverage", Range(0, 1)) = 0.5
        _CloudScale      ("Scale", Range(0.2, 4)) = 1.2
        _CloudSoftness   ("Edge softness (toon = small)", Range(0.005, 0.3)) = 0.04
        _CloudSteps      ("Shading steps", Range(2, 6)) = 3
        _CloudSpeed      ("Drift speed", Range(0, 0.2)) = 0.02

        [Header(Cloud Sea Below Horizon)]
        [Toggle] _CloudSea ("Cloud sea", Float) = 1
        _SeaCoverage ("Sea coverage", Range(0, 1)) = 0.6
        _SeaScale    ("Sea scale", Range(0.2, 4)) = 1.0

        [Header(Night)]
        _Night         ("Night (0 day, 1 night)", Range(0, 1)) = 0
        _NightZenith   ("Night zenith",  Color) = (0.03, 0.05, 0.18, 1)
        _NightHorizon  ("Night horizon", Color) = (0.16, 0.18, 0.40, 1)
        _StarDensity   ("Star density", Range(0, 1)) = 0.5
        _StarBrightness("Star brightness", Range(0, 2)) = 1
        _MoonSize      ("Moon size (radians)", Range(0.01, 0.15)) = 0.05

        [Header(Animation)]
        [Toggle] _Animate ("Animate (clouds, star twinkle)", Float) = 1
        _AnimSpeed ("Animation speed", Range(0, 3)) = 1
    }

    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" }
        Cull Off
        ZWrite Off

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "UnityCG.cginc"

            float4 _ZenithColor, _MidColor, _HorizonColor, _BelowColor;
            float  _GradientPower, _Bands, _BandSoftness, _HazeStrength, _HazeHeight, _Rotation;
            float  _UseSceneLight, _SunYaw, _SunPitch, _SunSize, _SunHalo;
            float4 _SunColor;
            float  _Clouds, _CloudCoverage, _CloudScale, _CloudSoftness, _CloudSteps, _CloudSpeed;
            float4 _CloudColor, _CloudShadeColor;
            float  _CloudSea, _SeaCoverage, _SeaScale;
            float  _Night, _StarDensity, _StarBrightness, _MoonSize;
            float4 _NightZenith, _NightHorizon;
            float  _Animate, _AnimSpeed;

            struct appdata { float4 vertex : POSITION; };
            struct v2f
            {
                float4 pos : SV_POSITION;
                float3 dir : TEXCOORD0;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                float a = radians(_Rotation);
                float c = cos(a);
                float s = sin(a);
                float3 d = v.vertex.xyz;
                o.dir = float3(c * d.x + s * d.z, d.y, -s * d.x + c * d.z);
                return o;
            }

            // ---------------- noise ----------------
            float hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float vnoise(float2 p)
            {
                float2 ip = floor(p);
                float2 f = frac(p);
                f = f * f * (3.0 - 2.0 * f);
                float a = hash21(ip);
                float b = hash21(ip + float2(1.0, 0.0));
                float c = hash21(ip + float2(0.0, 1.0));
                float d = hash21(ip + float2(1.0, 1.0));
                return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
            }

            float fbm(float2 p)
            {
                float v = 0.0;
                float a = 0.5;
                [unroll]
                for (int i = 0; i < 4; i++)
                {
                    v += a * vnoise(p);
                    p = p * 2.02 + float2(17.3, 9.1);
                    a *= 0.5;
                }
                return v;
            }

            // ---------------- helpers ----------------
            float Quant(float t)
            {
                if (_Bands < 0.5) return t;
                float bf = t * _Bands;
                return min((floor(bf) + smoothstep(0.5 - _BandSoftness, 0.5 + _BandSoftness, frac(bf))) / _Bands, 1.0);
            }

            float3 SunDir()
            {
                float3 L = _WorldSpaceLightPos0.xyz;
                if (_UseSceneLight > 0.5 && dot(L, L) > 0.0001)
                    return normalize(L);
                float yaw = radians(_SunYaw);
                float pit = radians(_SunPitch);
                return float3(cos(pit) * sin(yaw), sin(pit), cos(pit) * cos(yaw));
            }

            float Disc(float cosd, float size)
            {
                float c = cos(size);
                return smoothstep(c - 0.0006, c + 0.0006, cosd);
            }

            // Toon cloud layer: returns (rgb, coverage). Highlights face the sun, shading is stepped.
            float4 CloudLayer(float2 uv, float2 sunUV, float cov, float night, float sunGlow)
            {
                float thr = lerp(0.78, 0.30, saturate(cov));
                float den = fbm(uv);
                float mask = smoothstep(thr, thr + _CloudSoftness, den);
                if (mask <= 0.001) return float4(0, 0, 0, 0);

                float denS = fbm(uv + sunUV * 0.05);
                float light = saturate((den - denS) * 8.0 + 0.55);
                float thick = saturate((den - thr) * 4.0);
                light = lerp(light, light * 0.6 + 0.2, thick * 0.5);
                float s = floor(light * _CloudSteps + 0.5) / _CloudSteps;

                float3 c = lerp(_CloudShadeColor.rgb, _CloudColor.rgb, s);
                c += _SunColor.rgb * sunGlow * 0.25 * s;
                c = lerp(c, c * float3(0.35, 0.40, 0.60), night);
                return float4(c, mask);
            }

            float4 frag(v2f i) : SV_Target
            {
                float3 d = normalize(i.dir);
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;
                float night = _Night;

                float3 sunDir = SunDir();
                float sd = dot(d, sunDir);
                float2 sunUV = normalize(sunDir.xz + float2(0.0001, 0.0));

                // palette (day -> night)
                float3 zen = lerp(_ZenithColor.rgb, _NightZenith.rgb, night);
                float3 hor = lerp(_HorizonColor.rgb, _NightHorizon.rgb, night);
                float3 mid = lerp(_MidColor.rgb, (_NightZenith.rgb + _NightHorizon.rgb) * 0.5, night);
                float3 low = lerp(_BelowColor.rgb, _NightZenith.rgb * 0.6, night);

                // ---------------- toon gradient ----------------
                float3 col;
                if (d.y >= 0.0)
                {
                    float g = Quant(pow(saturate(d.y), _GradientPower));
                    col = lerp(hor, mid, smoothstep(0.0, 0.5, g));
                    col = lerp(col, zen, smoothstep(0.35, 1.0, g));
                }
                else
                {
                    float g = Quant(pow(saturate(-d.y), 0.6));
                    col = lerp(hor, low, g);
                }

                // ---------------- stars ----------------
                if (night > 0.01 && d.y > 0.0)
                {
                    float2 sUV = float2(atan2(d.z, d.x) * 0.15915494 + 0.5, asin(clamp(d.y, -1.0, 1.0)) * 0.6366198) * float2(220.0, 110.0);
                    float2 sc = floor(sUV);
                    float2 sf = frac(sUV) - 0.5;
                    float hs = hash21(sc);
                    float hs2 = hash21(sc + 7.7);
                    float starOn = step(1.0 - _StarDensity * 0.04, hs);
                    float tw = 0.7 + 0.3 * sin(tm * 3.0 + hs2 * 30.0);
                    float star = starOn * (1.0 - smoothstep(0.08, 0.2, length(sf + (hs2 - 0.5) * 0.4))) * tw;
                    col += star * _StarBrightness * night * smoothstep(0.0, 0.2, d.y);
                }

                // ---------------- sun ----------------
                float sunVis = (1.0 - night) * smoothstep(-0.02, 0.05, d.y);
                if (sunVis > 0.001)
                {
                    float disc = Disc(sd, _SunSize);
                    float rim = Disc(sd, _SunSize * 1.4) - disc;
                    float haloRaw = saturate((sd - cos(_SunSize * 7.0)) / (1.0 - cos(_SunSize * 7.0)));
                    float halo = floor(haloRaw * 3.0) / 3.0 * haloRaw;
                    col += _SunColor.rgb * halo * _SunHalo * 0.5 * sunVis;
                    col = lerp(col, _SunColor.rgb, rim * 0.5 * sunVis);
                    col = lerp(col, float3(1.0, 1.0, 0.92), disc * sunVis);
                }

                // ---------------- crescent moon ----------------
                float moonVis = night * smoothstep(-0.02, 0.05, d.y);
                if (moonVis > 0.001)
                {
                    float3 moonDir = -sunDir;
                    float3 offDir = normalize(moonDir + normalize(cross(moonDir, float3(0, 1, 0))) * 0.03 + float3(0, 0.02, 0));
                    float moon = Disc(dot(d, moonDir), _MoonSize) * (1.0 - Disc(dot(d, offDir), _MoonSize));
                    col = lerp(col, float3(0.96, 0.96, 0.85), moon * moonVis);
                }

                // ---------------- clouds above the horizon ----------------
                if (_Clouds > 0.5 && d.y > 0.0)
                {
                    float fadeH = smoothstep(0.0, 0.2, d.y);
                    float glow = pow(saturate(sd), 8.0) * (1.0 - night);

                    float2 uv2 = d.xz / (d.y + 0.4) * _CloudScale * 0.6 + float2(tm * _CloudSpeed * 0.6, 3.7);
                    float4 c2 = CloudLayer(uv2, sunUV, _CloudCoverage * 0.8, night, glow);
                    col = lerp(col, c2.rgb, c2.a * fadeH * 0.9);

                    float2 uv1 = d.xz / (d.y + 0.25) * _CloudScale + float2(tm * _CloudSpeed, 0.0);
                    float4 c1 = CloudLayer(uv1, sunUV, _CloudCoverage, night, glow);
                    col = lerp(col, c1.rgb, c1.a * fadeH);
                }

                // ---------------- cloud sea below the horizon ----------------
                if (_CloudSea > 0.5 && d.y < 0.0)
                {
                    float dn = -d.y;
                    float fadeH = smoothstep(0.03, 0.22, dn);
                    float2 uvS = d.xz / (dn + 0.12) * _SeaScale + float2(tm * _CloudSpeed * 0.8, 11.3);
                    float4 cs = CloudLayer(uvS, sunUV, _SeaCoverage, night, 0.0);
                    col = lerp(col, cs.rgb, cs.a * fadeH);
                }

                // ---------------- horizon haze ----------------
                float haze = (1.0 - smoothstep(0.0, _HazeHeight, abs(d.y))) * _HazeStrength;
                col = lerp(col, hor, haze);

                return float4(col, 1.0);
            }
            ENDCG
        }
    }

    Fallback Off
}
