// Toon Padlock - Built-in RP and URP
// Put on a standard Unity Cube (scale 1,1,1). Lock front (keyhole) faces +Z.
// _Progress: 0 = locked, 1 = fully unlocked. LockController.cs animates it from a bool,
// or you can animate _Progress yourself (Animator / Timeline / your own code).
// Unlock animation: body jiggles + LED turns green -> shackle lifts out -> swings open.
Shader "Custom/ToonLock"
{
    Properties
    {
        _Progress      ("Unlock progress (0 locked, 1 open)", Range(0, 1)) = 0
        _BodyColor     ("Body",            Color) = (0.95, 0.72, 0.20, 1)
        _PlateColor    ("Face plate / collars", Color) = (1.00, 0.85, 0.40, 1)
        _ShackleColor  ("Shackle",         Color) = (0.72, 0.76, 0.82, 1)
        _KeyholeColor  ("Keyhole",         Color) = (0.12, 0.08, 0.06, 1)
        _LockedLed     ("LED locked",      Color) = (0.95, 0.20, 0.20, 1)
        _UnlockedLed   ("LED unlocked",    Color) = (0.30, 0.95, 0.40, 1)
        _OutlineColor  ("Outline",         Color) = (0.15, 0.08, 0.04, 1)
        _OutlineWidth  ("Outline width",   Range(0.002, 0.03)) = 0.01
        _Bands         ("Light bands",     Range(2, 5)) = 3
        _ShadowAmount  ("Shadow darkness", Range(0, 1)) = 0.45
        _RimStrength   ("Rim light",       Range(0, 1)) = 0.2
        _LightYaw     ("Light yaw (degrees)",   Range(0, 360)) = 127
        _LightPitch   ("Light pitch (degrees)", Range(5, 90))  = 58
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

            fixed4 _BodyColor, _PlateColor, _ShackleColor, _KeyholeColor;
            fixed4 _LockedLed, _UnlockedLed, _OutlineColor;
            float _Progress, _OutlineWidth, _Bands, _ShadowAmount, _RimStrength;
            float _LightYaw, _LightPitch;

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

            // Material ids: 0 body, 1 shackle, 2 keyhole, 3 plate / collars, 5 LED

            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            float sdBox2(float2 p, float2 b)
            {
                float2 q = abs(p) - b;
                return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
            }

            float sdCylY(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.xz) - r, abs(p.y) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdVCap(float3 q, float y0, float y1, float r)
            {
                q.y -= clamp(q.y, y0, y1);
                return length(q) - r;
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

            float2 Map(float3 p)
            {
                float prog = saturate(_Progress);

                // little "click" jiggle at the start of the unlock
                float shake = 0.005 * sin(prog * 220.0) * (1.0 - smoothstep(0.0, 0.18, prog));
                p.x += shake;

                // ----- body -----
                float body = sdRoundBox(p - float3(0, -0.12, 0), float3(0.28, 0.22, 0.12), 0.06);
                float2 res = float2(body, 0.0);

                // ----- face plate -----
                float plate = sdRoundBox(p - float3(0, -0.12, 0.115), float3(0.21, 0.16, 0.015), 0.01);
                res = Un(res, float2(plate, 3.0));

                // ----- keyhole (circle + slot) -----
                float dk = min(length(p.xy - float2(0.0, -0.09)) - 0.032,
                               sdBox2(p.xy - float2(0.0, -0.15), float2(0.014, 0.05)));
                float key = max(dk, abs(p.z - 0.13) - 0.005);
                res = Un(res, float2(key, 2.0));

                // ----- collars where the shackle enters the body -----
                float collar = sdCylY(float3(abs(p.x) - 0.14, p.y - 0.112, p.z), 0.058, 0.014);
                res = Un(res, float2(collar, 3.0));

                // ----- status LED -----
                float led = length(p - float3(0.0, 0.07, 0.115)) - 0.018;
                res = Un(res, float2(led, 5.0));

                // ----- shackle: lifts out, then swings open around its left leg -----
                float lift = 0.06 * smoothstep(0.0, 0.35, prog);
                float ang  = 2.4  * smoothstep(0.30, 1.0, prog);

                float3 s = p - float3(-0.14, 0.0, 0.0);   // pivot = left leg
                s.y -= lift;
                s.xz = Rot(s.xz, -ang);
                s.x -= 0.14;                              // back to design space (legs at x = +-0.14)

                float legL = sdVCap(s - float3(-0.14, 0.0, 0.0), 0.00, 0.24, 0.04);
                float legR = sdVCap(s - float3( 0.14, 0.0, 0.0), 0.06, 0.24, 0.04);
                float2 a = float2(s.x, s.y - 0.24);
                float arc = (a.y > 0.0) ? (length(float2(length(a) - 0.14, s.z)) - 0.04) : 100000.0;
                float shackle = min(min(legL, legR), arc);
                res = Un(res, float2(shackle * 0.8, 1.0));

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

            float3 LightDirWS()
            {
                float yaw = radians(_LightYaw);
                float pit = radians(_LightPitch);
                return float3(cos(pit) * sin(yaw), sin(pit), cos(pit) * cos(yaw));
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
                if (Is(id, 1.0)) col = _ShackleColor.rgb;
                else if (Is(id, 2.0)) col = _KeyholeColor.rgb;
                else if (Is(id, 3.0)) col = _PlateColor.rgb;
                else if (Is(id, 5.0))
                    col = lerp(_LockedLed.rgb, _UnlockedLed.rgb, smoothstep(0.0, 0.15, _Progress));

                // ----- toon lighting -----
                float3 L = normalize(mul((float3x3)unity_WorldToObject, LightDirWS()));
                float ndl = dot(n, L) * 0.5 + 0.5;
                float band = saturate(floor(ndl * _Bands) / (_Bands - 1.0));
                float shadowAmt = Is(id, 5.0) ? _ShadowAmount * 0.3 : _ShadowAmount;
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