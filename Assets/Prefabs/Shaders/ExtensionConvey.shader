// Toon Conveyor Extension - connected modular segment
// Unity 6 / Built-in RP and URP (CGPROGRAM compatibility)
// Attach to a standard Cube (local scale 1,1,1).
// Conveyor direction: local +X. Keep connected segments aligned on X.
// Decorative cargo is shader-animated; use a C# mover for physics/gameplay cargo.

Shader "Custom/ToonConveyorExtension"
{
    Properties
    {
        _BeltColor      ("Worn charcoal belt", Color) = (0.105, 0.125, 0.135, 1)
        _BeltStripe     ("Belt seam", Color) = (0.23, 0.25, 0.24, 1)
        _FrameColor     ("Faded factory teal", Color) = (0.25, 0.39, 0.38, 1)
        _RustColor      ("Rust / safety orange", Color) = (0.68, 0.30, 0.12, 1)
        _MetalColor     ("Worn metal", Color) = (0.43, 0.46, 0.44, 1)
        _CargoColor     ("Cardboard cargo", Color) = (0.63, 0.43, 0.25, 1)
        _CargoTopColor  ("Cardboard top", Color) = (0.82, 0.66, 0.43, 1)
        _OutlineColor   ("Outline", Color) = (0.075, 0.065, 0.052, 1)

        _BeltSpeed      ("Belt / cargo speed", Range(0, 0.4)) = 0.10
        _StripeDensity  ("Belt seam density", Range(4, 32)) = 16
        _CargoPeriod    ("Cargo spacing", Range(0.12, 0.6)) = 0.32
        _CargoSize      ("Cargo size", Range(0.02, 0.12)) = 0.055
        _CargoHeight    ("Cargo height above belt", Range(0.01, 0.08)) = 0.035
        _CargoZSpread   ("Cargo side-to-side variation", Range(0, 0.07)) = 0.025
        _ShowCargo      ("Show moving cargo", Range(0, 1)) = 1

        _BeltWidth      ("Belt half-width", Range(0.08, 0.20)) = 0.12
        _RailHeight     ("Rail height", Range(0.015, 0.07)) = 0.04
        _LegHeight      ("Leg height", Range(0.10, 0.35)) = 0.25
        _ShowStartRoller("Show start roller", Range(0, 1)) = 0
        _ShowEndRoller  ("Show end roller", Range(0, 1)) = 1

        _OutlineWidth   ("Outline width", Range(0.002, 0.03)) = 0.012
        _Bands          ("Toon light bands", Range(2, 5)) = 3
        _ShadowAmount   ("Shadow darkness", Range(0, 1)) = 0.42
        _RimStrength    ("Rim light", Range(0, 1)) = 0.12
        _RollerSpeed    ("Roller rotation speed", Range(0, 8)) = 2.0
        _LightDir       ("Light direction (world)", Vector) = (0.4, 0.8, -0.3, 0)
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        Cull Back
        ZWrite On

        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            fixed4 _BeltColor, _BeltStripe, _FrameColor, _RustColor;
            fixed4 _MetalColor, _CargoColor, _CargoTopColor, _OutlineColor;
            float _BeltSpeed, _StripeDensity, _CargoPeriod, _CargoSize;
            float _CargoHeight, _CargoZSpread, _ShowCargo;
            float _BeltWidth, _RailHeight, _LegHeight;
            float _ShowStartRoller, _ShowEndRoller;
            float _OutlineWidth, _Bands, _ShadowAmount, _RimStrength;
            float _RollerSpeed;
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

            float sdRoundBox(float3 p, float3 b, float r)
            {
                float3 q = abs(p) - b + r;
                return length(max(q, 0.0)) +
                       min(max(q.x, max(q.y, q.z)), 0.0) - r;
            }

            // Cylinder with axis along local Z.
            float sdCylZ(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.xy) - r, abs(p.z) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float2 Un(float2 a, float2 b)
            {
                return (a.x < b.x) ? a : b;
            }

            // Repeated small cardboard packages travelling along +X.
            // Cargo is deliberately limited to this segment's bounds.
            float CargoSDF(float3 p)
            {
                float period = max(_CargoPeriod, 0.12);
                float travel = _BeltSpeed * _Time.y;
                float u = p.x - travel;
                float cell = floor(u / period);
                float cx = (cell + 0.5) * period + travel;

                // Keep each package fully within the segment.
                if (cx < -0.43 || cx > 0.43) return 10.0;

                float seed = frac(sin(cell * 127.1 + 19.7) * 43758.5453);
                float z = (seed - 0.5) * 2.0 * _CargoZSpread;
                float sizeVar = lerp(0.78, 1.12, seed);
                float s = _CargoSize * sizeVar;

                float3 center = float3(cx, 0.145 + _CargoHeight, z);
                float3 halfSize = float3(s * 1.25, s * 0.62, s);
                return sdRoundBox(p - center, halfSize, 0.004);
            }

            float2 Map(float3 p)
            {
                // IDs: 1 frame, 2 belt, 3 metal, 4 cargo sides, 5 cargo top
                float2 res = float2(10000.0, -1.0);

                // Belt deck
                float belt = sdRoundBox(
                    p - float3(0, 0.12, 0),
                    float3(0.50, 0.012, _BeltWidth),
                    0.006);
                res = Un(res, float2(belt, 2.0));

                // Side rails, with a worn orange top strip.
                float railZ = _BeltWidth + 0.012;
                float railHalfY = _RailHeight * 0.5;

                float railL = sdRoundBox(
                    p - float3(0, 0.145, -railZ),
                    float3(0.50, railHalfY, 0.012), 0.004);
                res = Un(res, float2(railL, 1.0));

                float railR = sdRoundBox(
                    p - float3(0, 0.145, railZ),
                    float3(0.50, railHalfY, 0.012), 0.004);
                res = Un(res, float2(railR, 1.0));

                // Narrow safety-orange rail caps.
                float capL = sdRoundBox(
                    p - float3(0, 0.145 + railHalfY, -railZ),
                    float3(0.47, 0.006, 0.013), 0.003);
                res = Un(res, float2(capL, 6.0));

                float capR = sdRoundBox(
                    p - float3(0, 0.145 + railHalfY, railZ),
                    float3(0.47, 0.006, 0.013), 0.003);
                res = Un(res, float2(capR, 6.0));

                // End rollers: omit the start roller on connected segments.
                if (_ShowStartRoller > 0.5)
                {
                    float r0 = sdCylZ(
                        p - float3(-0.455, 0.12, 0),
                        0.028, _BeltWidth + 0.012);
                    res = Un(res, float2(r0, 3.0));
                }

                if (_ShowEndRoller > 0.5)
                {
                    float r1 = sdCylZ(
                        p - float3(0.455, 0.12, 0),
                        0.028, _BeltWidth + 0.012);
                    res = Un(res, float2(r1, 3.0));
                }

                // Four legs.
                float legTop = 0.095;
                float legBottom = legTop - _LegHeight;
                float legCy = (legTop + legBottom) * 0.5;
                float legHy = _LegHeight * 0.5;
                float legZ = _BeltWidth - 0.015;

                float l1 = sdRoundBox(p - float3(-0.34, legCy, -legZ),
                    float3(0.018, legHy, 0.018), 0.004);
                float l2 = sdRoundBox(p - float3(-0.34, legCy, legZ),
                    float3(0.018, legHy, 0.018), 0.004);
                float l3 = sdRoundBox(p - float3(0.34, legCy, -legZ),
                    float3(0.018, legHy, 0.018), 0.004);
                float l4 = sdRoundBox(p - float3(0.34, legCy, legZ),
                    float3(0.018, legHy, 0.018), 0.004);

                res = Un(res, float2(l1, 1.0));
                res = Un(res, float2(l2, 1.0));
                res = Un(res, float2(l3, 1.0));
                res = Un(res, float2(l4, 1.0));

                // Cross braces underneath the belt.
                float brace1 = sdRoundBox(p - float3(0, legTop - 0.035, -legZ),
                    float3(0.37, 0.018, 0.012), 0.004);
                float brace2 = sdRoundBox(p - float3(0, legTop - 0.035, legZ),
                    float3(0.37, 0.018, 0.012), 0.004);
                res = Un(res, float2(brace1, 1.0));
                res = Un(res, float2(brace2, 1.0));

                // Decorative metal axle hubs at both ends.
                float hubL = sdCylZ(p - float3(-0.455, 0.12, 0), 0.012, _BeltWidth + 0.018);
                float hubR = sdCylZ(p - float3(0.455, 0.12, 0), 0.012, _BeltWidth + 0.018);
                res = Un(res, float2(hubL, 3.0));
                res = Un(res, float2(hubR, 3.0));

                // Moving cargo on the belt.
                if (_ShowCargo > 0.5)
                {
                    float cargo = CargoSDF(p);
                    res = Un(res, float2(cargo, 4.0));
                }

                return res;
            }

            float3 CalcNormal(float3 p)
            {
                float e = 0.0015;
                float3 n;
                n.x = Map(p + float3(e,0,0)).x - Map(p - float3(e,0,0)).x;
                n.y = Map(p + float3(0,e,0)).x - Map(p - float3(0,e,0)).x;
                n.z = Map(p + float3(0,0,e)).x - Map(p - float3(0,0,e)).x;
                return normalize(n);
            }

            bool Is(float a, float b) { return abs(a-b) < 0.5; }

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
                    float3 camObj = mul(unity_WorldToObject,
                        float4(_WorldSpaceCameraPos, 1.0)).xyz;
                    rd = normalize(i.objPos - camObj);
                }

                float t = 0.0;
                float minD = 100000.0;
                float2 h = float2(100000.0, -1.0);
                bool hit = false;

                [loop]
                for (int s = 0; s < 112; s++)
                {
                    float3 pp = ro + rd * t;
                    h = Map(pp);
                    minD = min(minD, h.x);
                    if (h.x < 0.001) { hit = true; break; }
                    t += max(h.x * 0.85, 0.0005);
                    if (t > 2.0) break;
                }

                float4 clipSurf = UnityObjectToClipPos(float4(ro, 1));
                float depthSurf = clipSurf.z / clipSurf.w;
                #if defined(SHADER_API_GLCORE) || defined(SHADER_API_GLES3) || defined(SHADER_API_GLES)
                    depthSurf = depthSurf * 0.5 + 0.5;
                #endif

                if (!hit)
                {
                    outDepth = depthSurf;
                    if (minD < _OutlineWidth) return _OutlineColor;
                    discard;
                }

                float3 hp = ro + rd * t;
                float3 n = CalcNormal(hp);

                float4 clip = UnityObjectToClipPos(float4(hp, 1));
                float d = clip.z / clip.w;
                #if defined(SHADER_API_GLCORE) || defined(SHADER_API_GLES3) || defined(SHADER_API_GLES)
                    d = d * 0.5 + 0.5;
                #endif
                outDepth = d;

                float id = h.y;
                fixed3 col = _FrameColor.rgb;

                if (Is(id, 2.0))
                {
                    // Animated belt seams move in +X, matching the cargo.
                    float worldX = mul(unity_ObjectToWorld, float4(hp, 1)).x;
                    float phase = frac((worldX - _BeltSpeed * _Time.y) * _StripeDensity);
                    float seam = smoothstep(0.43, 0.50, phase) *
                                 (1.0 - smoothstep(0.50, 0.57, phase));
                    col = lerp(_BeltColor.rgb, _BeltStripe.rgb, seam * 0.85);
                }
                else if (Is(id, 1.0)) col = _FrameColor.rgb;
                else if (Is(id, 3.0))
                {
                    // Subtle rotating highlight gives rollers a sense of motion.
                    float angle = atan2(hp.y - 0.12, hp.x);
                    float glint = 0.5 + 0.5 * sin(angle * 8.0 + _Time.y * _RollerSpeed);
                    col = lerp(_MetalColor.rgb * 0.78, _MetalColor.rgb * 1.18, glint);
                }
                else if (Is(id, 4.0))
                {
                    col = (hp.y > 0.155) ? _CargoTopColor.rgb : _CargoColor.rgb;
                }
                else if (Is(id, 6.0)) col = _RustColor.rgb;

                float3 L = normalize(mul((float3x3)unity_WorldToObject,
                    normalize(_LightDir.xyz)));
                float ndl = dot(n, L) * 0.5 + 0.5;
                float band = saturate(floor(ndl * _Bands) / max(_Bands - 1.0, 1.0));
                col *= lerp(1.0 - _ShadowAmount, 1.0, band);

                float ndv = saturate(dot(n, -rd));
                col += step(0.68, 1.0 - ndv) * _RimStrength;
                if (ndv < 0.10) col = _OutlineColor.rgb;

                return fixed4(col, 1.0);
            }
            ENDCG
        }
    }
    FallBack "Diffuse"
}
