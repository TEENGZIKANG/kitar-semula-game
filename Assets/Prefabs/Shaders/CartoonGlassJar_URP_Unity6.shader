// JamJar.shader
// Procedural glass jam jar, raymarched inside a unit cube (Unity default Cube, uniform scale).
// Works in Built-in RP and URP (unlit transparent pass).
Shader "Custom/JamJar"
{
    Properties
    {
        [Header(Size)]
        _JarScale    ("Overall Size", Range(0.2, 1.4)) = 1.0
        _JarWidth    ("Width", Range(0.5, 1.5)) = 1.0
        _JarHeight   ("Height", Range(0.5, 1.5)) = 1.0

        [Header(Glass)]
        _GlassTint   ("Glass Tint", Color) = (0.80, 0.95, 0.90, 1)
        _IOR         ("Index of Refraction", Range(1.0, 2.0)) = 1.5
        _GlassOpacity("Glass Base Opacity", Range(0, 0.5)) = 0.06

        [Header(Jam)]
        _JamColor    ("Jam Color", Color) = (0.62, 0.03, 0.08, 1)
        _JamDensity  ("Jam Density", Range(0.5, 20)) = 7
        _JamLevel    ("Jam Fill Level", Range(0, 1)) = 0.85
        _BackLight   ("Back Light (glow)", Color) = (1.0, 0.75, 0.55, 1)

        [Header(Lid)]
        _LidColor    ("Lid Color", Color) = (0.75, 0.10, 0.10, 1)
        _LidKnurl    ("Lid Ridges", Range(0, 0.4)) = 0.12

        [Header(Label)]
        _LabelTex    ("Label Texture", 2D) = "white" {}
        _LabelColor  ("Label Tint", Color) = (0.97, 0.93, 0.82, 1)
        _LabelAngle  ("Label Half Angle (rad)", Range(0.2, 1.5)) = 0.95
        _LabelBottom ("Label Bottom (0-1 of body)", Range(0, 1)) = 0.13
        _LabelTop    ("Label Top (0-1 of body)", Range(0, 1)) = 0.65

        [Header(Environment)]
        _SkyColor    ("Sky", Color) = (0.45, 0.62, 0.85, 1)
        _HorizonColor("Horizon", Color) = (0.85, 0.88, 0.92, 1)
        _GroundColor ("Ground", Color) = (0.18, 0.16, 0.15, 1)
        _LightDir    ("Light Direction (world)", Vector) = (0.5, 0.7, -0.4, 0)
        _EnvIntensity("Env Intensity", Range(0, 3)) = 1
    }

    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }

        Pass
        {
            Blend One OneMinusSrcAlpha   // premultiplied alpha
            ZWrite Off
            Cull Back

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "UnityCG.cginc"

            fixed4 _GlassTint, _JamColor, _BackLight, _LidColor, _LabelColor;
            fixed4 _SkyColor, _HorizonColor, _GroundColor;
            float4 _LightDir;
            float  _JarScale, _JarWidth, _JarHeight;
            float  _IOR, _GlassOpacity, _JamDensity, _JamLevel, _LidKnurl;
            float  _LabelAngle, _LabelBottom, _LabelTop, _EnvIntensity;
            sampler2D _LabelTex;

            // Jar layout (jar space), computed once per pixel from the size properties
            static float gW;        // width multiplier
            static float gBodyH;    // full body height
            static float gYB;       // y of the jar bottom (jar is centered vertically)
            static float gBodyTop;  // y of the top of the body

            void setupJar()
            {
                gW = _JarWidth;
                gBodyH = 0.54 * _JarHeight;
                float total = gBodyH + 0.19;           // body + neck + lid
                gYB = -0.5 * total;
                gBodyTop = gYB + gBodyH;
            }

            struct appdata { float4 vertex : POSITION; };
            struct v2f
            {
                float4 pos    : SV_POSITION;
                float3 objPos : TEXCOORD0;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.objPos = v.vertex.xyz;
                return o;
            }

            // ---------------------------------------------------------------- SDFs
            float sdCylY(float3 p, float r, float h)
            {
                float2 d = abs(float2(length(p.xz), p.y)) - float2(r, h);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdRoundCylY(float3 p, float r, float h, float rr)
            {
                return sdCylY(p, r - rr, h - rr) - rr;
            }

            float smin(float a, float b, float k)
            {
                float h = saturate(0.5 + 0.5 * (b - a) / k);
                return lerp(b, a, h) - k * h * (1.0 - h);
            }

            float glassSDF(float3 p)
            {
                float body = sdRoundCylY(p - float3(0, gYB + gBodyH * 0.5, 0), 0.32 * gW, gBodyH * 0.5, 0.06);
                float neck = sdRoundCylY(p - float3(0, gBodyTop + 0.02, 0),     0.25 * gW, 0.05,        0.02);
                return smin(body, neck, 0.04);
            }

            float lidSDF(float3 p)
            {
                return sdRoundCylY(p - float3(0, gBodyTop + 0.13, 0), 0.27 * gW, 0.06, 0.012);
            }

            // returns (distance, id) id: 0 = glass, 1 = lid
            float2 map(float3 p)
            {
                float g = glassSDF(p);
                float l = lidSDF(p);
                return (g < l) ? float2(g, 0) : float2(l, 1);
            }

            float3 calcNormal(float3 p)
            {
                float2 e = float2(1, -1) * 0.0005;
                return normalize(
                    e.xyy * map(p + e.xyy).x +
                    e.yyx * map(p + e.yyx).x +
                    e.yxy * map(p + e.yxy).x +
                    e.xxx * map(p + e.xxx).x);
            }

            // ---------------------------------------------------------------- helpers
            float3 toWorldDir(float3 v)
            {
                return normalize(mul((float3x3)unity_ObjectToWorld, v));
            }

            // Fake studio environment: gradient sky, sun spot and two window strips
            float3 Env(float3 r)
            {
                float h = r.y;
                float3 c = lerp(_HorizonColor.rgb, _SkyColor.rgb, saturate(h));
                c = lerp(c, _GroundColor.rgb, saturate(-h * 2.0));

                float3 L = normalize(_LightDir.xyz);
                c += pow(saturate(dot(r, L)), 300.0) * 8.0;

                float2 a  = normalize(r.xz + 1e-5);
                float2 la = normalize(L.xz + 1e-5);
                float vert = smoothstep(-0.1, 0.1, h) * smoothstep(0.8, 0.5, h);
                c += smoothstep(0.93, 0.95, dot(a, la))  * vert * 3.0;   // main window
                c += smoothstep(0.97, 0.98, dot(a, -la)) * vert * 1.2;   // thin rim strip
                return c * _EnvIntensity;
            }

            // Ray vs finite cylinder (the jam). Returns entry/exit distances.
            bool jamIntersect(float3 p, float3 d, float top, out float tN, out float tF, out bool topHit)
            {
                tN = 0; tF = 0; topHit = false;
                float R = 0.30 * gW;
                float bottom = gYB + 0.04;

                float a = dot(d.xz, d.xz);
                if (a < 1e-6) return false;
                float b = dot(p.xz, d.xz);
                float c = dot(p.xz, p.xz) - R * R;
                float disc = b * b - a * c;
                if (disc < 0) return false;

                float sq = sqrt(disc);
                float c0 = (-b - sq) / a;
                float c1 = (-b + sq) / a;

                float dy = abs(d.y) < 1e-5 ? 1e-5 : d.y;
                float ta = (bottom - p.y) / dy;
                float tb = (top - p.y) / dy;
                float s0 = min(ta, tb);
                float s1 = max(ta, tb);

                tN = max(max(c0, s0), 0.0);
                tF = min(c1, s1);
                topHit = (s0 > c0) && (d.y < 0);
                return tN < tF;
            }

            // ---------------------------------------------------------------- fragment
            fixed4 frag(v2f i) : SV_Target
            {
                setupJar();

                // Overall size: shrink/grow the jar by scaling the ray origin into "jar space"
                float3 rd;
                if (unity_OrthoParams.w > 0.5)
                {
                    // Orthographic camera (isometric): all rays are parallel to the camera's forward axis
                    float3 fwdW = -UNITY_MATRIX_V[2].xyz;
                    rd = normalize(mul((float3x3)unity_WorldToObject, fwdW));
                }
                else
                {
                    // Perspective camera: rays fan out from the camera position
                    float3 camObj = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1)).xyz;
                    rd = normalize(i.objPos - camObj);
                }
                float3 ro = i.objPos / _JarScale;

                // ---- raymarch the jar + lid
                float t = 0;
                float tMax = 2.5 / _JarScale;
                float2 h = float2(1, 0);
                bool hit = false;
                [loop]
                for (int s = 0; s < 128; s++)
                {
                    h = map(ro + rd * t);
                    if (h.x < 0.0005) { hit = true; break; }
                    t += h.x * 0.9;
                    if (t > tMax) break;
                }
                if (!hit) discard;

                float3 p  = ro + rd * t;
                float3 n  = calcNormal(p);
                float3 rdW = toWorldDir(rd);
                float3 nW  = toWorldDir(n);
                float3 L   = normalize(_LightDir.xyz);

                // ---- lid (opaque metal)
                if (h.y > 0.5)
                {
                    float ang = atan2(p.z, p.x);
                    float3 nn = n;
                    if (abs(n.y) < 0.5) // side wall: add ridges
                    {
                        float ridge = sin(ang * 70.0) * _LidKnurl;
                        nn = normalize(n + float3(cos(ang), 0, sin(ang)) * ridge);
                    }
                    float3 nnW = toWorldDir(nn);
                    float3 rW  = reflect(rdW, nnW);
                    float ndl = saturate(dot(nnW, L)) * 0.7 + 0.3;
                    float3 col = _LidColor.rgb * ndl * 0.8 + Env(rW) * 0.35 * lerp(float3(1,1,1), _LidColor.rgb, 0.5);
                    col += pow(saturate(dot(rW, L)), 60.0) * 0.6;
                    return fixed4(col, 1);
                }

                // ---- paper label on the outside of the body
                float radius = length(p.xz);
                float ang = atan2(p.x, -p.z); // 0 = facing -Z (cube front)
                float yLo = gYB + _LabelBottom * gBodyH;
                float yHi = gYB + _LabelTop * gBodyH;
                if (radius > 0.30 * gW && p.y > yLo && p.y < yHi && abs(ang) < _LabelAngle)
                {
                    float2 uv = float2(ang / (2 * _LabelAngle) + 0.5,
                                       (p.y - yLo) / max(yHi - yLo, 1e-4));
                    float3 lab = tex2Dlod(_LabelTex, float4(uv, 0, 0)).rgb * _LabelColor.rgb;
                    float ndl = saturate(dot(nW, L)) * 0.6 + 0.4;
                    lab *= ndl;
                    float edge = smoothstep(0, 0.02, _LabelAngle - abs(ang)) *
                                 smoothstep(0, 0.01, p.y - yLo) *
                                 smoothstep(0, 0.01, yHi - p.y);
                    return fixed4(lab * edge, edge);
                }

                // ---- glass shading
                float ndv = saturate(dot(nW, -rdW));
                float F0 = 0.04;
                float F = F0 + (1 - F0) * pow(1 - ndv, 5.0);

                float3 reflCol = Env(reflect(rdW, nW));

                // refract into the jar and look for the jam
                float3 rIn = refract(rd, n, 1.0 / _IOR);
                if (dot(rIn, rIn) < 1e-4) rIn = reflect(rd, n);
                rIn = normalize(rIn);

                float jamBottom = gYB + 0.04;
                float jamMaxTop = gBodyTop - 0.03;
                float top = lerp(jamBottom, jamMaxTop, _JamLevel);
                float tN, tF; bool topHit;
                bool jam = jamIntersect(p, rIn, top, tN, tF, topHit);

                float3 jamCol = 0;
                float jamA = 0;
                if (jam)
                {
                    float3 q  = p + rIn * tN;
                    float3 jn = topHit ? float3(0, 1, 0) : normalize(float3(q.x, 0, q.z));
                    float3 jnW = toWorldDir(jn);
                    float3 vdW = toWorldDir(rIn);

                    float thick = (tF - tN) * _JarScale; // keep absorption consistent when resized
                    float3 absorb = (1.0 - _JamColor.rgb) * _JamDensity;
                    float3 trans = exp(-absorb * thick);

                    float ndl = saturate(dot(jnW, L)) * 0.5 + 0.5;
                    float3 H = normalize(L - vdW);
                    float spec = pow(saturate(dot(jnW, H)), 120.0) * (topHit ? 1.0 : 0.35);

                    jamCol = trans * _BackLight.rgb
                           + _JamColor.rgb * 0.18 * ndl
                           + spec * 0.8;
                    jamA = 0.97;
                }

                float glassA = _GlassOpacity + 0.25 * pow(1 - ndv, 2.0);

                float3 col = reflCol * F
                           + _GlassTint.rgb * glassA * 0.6
                           + (1 - F) * jamCol * jamA;
                float a = saturate(F + glassA + (1 - F) * jamA);

                return fixed4(col, a);
            }
            ENDCG
        }
    }
    FallBack Off
}