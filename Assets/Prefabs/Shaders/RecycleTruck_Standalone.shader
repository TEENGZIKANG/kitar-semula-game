Shader "Recycle/TruckToon"
{
    Properties
    {
        [Header(Toon look)]
        _ShadowColor("Shadow tint", Color) = (0.5, 0.55, 0.8, 1)
        _OutlineColor("Outline color", Color) = (0.1, 0.08, 0.12, 1)
        _OutlineWidth("Outline width (fraction of height)", Range(0, 0.06)) = 0.018
        _CreaseStrength("Inner crease lines", Range(0, 2)) = 1
        _SpecStrength("Highlight strength", Range(0, 1)) = 0.6

        [Header(Colors)]
        _CargoColor("Cargo box", Color) = (0.97, 0.97, 0.95, 1)
        _AccentColor("Cab and stripes", Color) = (0.86, 0.14, 0.16, 1)
        _GlassColor("Glass", Color) = (0.55, 0.8, 0.95, 1)
        _ChassisColor("Chassis and grille", Color) = (0.2, 0.21, 0.24, 1)
        _BumperColor("Bumper", Color) = (0.55, 0.57, 0.6, 1)
        _TireColor("Tire", Color) = (0.1, 0.1, 0.12, 1)
        _HubColor("Hub", Color) = (0.75, 0.77, 0.8, 1)
        _DoorColor("Rear roll-up door", Color) = (0.82, 0.84, 0.87, 1)
        _InteriorColor("Cargo interior", Color) = (0.7, 0.72, 0.78, 1)
        _RampColor("Ramp", Color) = (0.38, 0.4, 0.45, 1)
        _CrateA("Crate A", Color) = (0.82, 0.62, 0.38, 1)
        _CrateB("Crate B", Color) = (0.35, 0.6, 0.9, 1)
        _CrateC("Crate C", Color) = (0.3, 0.75, 0.45, 1)

        [Header(Shape)]
        _CabFraction("Cab length (fraction)", Range(0.15, 0.4)) = 0.27
        _CabHeight("Cab height (fraction of body)", Range(0.4, 0.9)) = 0.66
        _WheelRadius("Wheel radius (fraction of height)", Range(0.08, 0.3)) = 0.17
        _RearSpace("Empty rear space for ramp and pile", Range(0, 0.4)) = 0.2
        _Margin("Edge margin", Range(0.01, 0.1)) = 0.03
        [Toggle] _ShowPile("Show crate pile behind truck", Float) = 1
        _CrateCols("Crate columns", Range(1, 6)) = 3
        _CrateRows("Crate rows", Range(1, 8)) = 4

        [Header(Set by TruckController)]
        _BoundsMin("Bounds min", Vector) = (-0.5, -0.5, -0.5, 0)
        _BoundsMax("Bounds max", Vector) = (0.5, 0.5, 0.5, 0)
        _Pitch("Pitch (radians)", Float) = 0
        _Roll("Roll (radians)", Float) = 0
        _Bob("Bob (fraction of height)", Float) = 0
        _Shake("Shake (fraction of height)", Float) = 0
        _WheelPhase("Wheel phase (radians)", Float) = 0
        _Load("Load 0..1", Range(0, 1)) = 0
        _LoadPulse("Load pulse", Range(0, 1)) = 0
        _Headlights("Headlights", Range(0, 1)) = 0
        _Brake("Brake lights", Range(0, 1)) = 0
        _DoorOpen("Door open 0..1", Range(0, 1)) = 0

        [Header(Purchase preview)]
        _PreviewAlpha("Preview opacity", Range(0, 1)) = 1
        _PreviewDim("Preview brightness", Range(0, 1)) = 1
        _ZWrite("Depth write", Float) = 1
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" "RenderPipeline"="UniversalPipeline" }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

        CBUFFER_START(UnityPerMaterial)
            float4 _ShadowColor;
            float4 _OutlineColor;
            float4 _CargoColor;
            float4 _AccentColor;
            float4 _GlassColor;
            float4 _ChassisColor;
            float4 _BumperColor;
            float4 _TireColor;
            float4 _HubColor;
            float4 _DoorColor;
            float4 _InteriorColor;
            float4 _RampColor;
            float4 _CrateA;
            float4 _CrateB;
            float4 _CrateC;
            float4 _BoundsMin;
            float4 _BoundsMax;
            float _OutlineWidth;
            float _CreaseStrength;
            float _SpecStrength;
            float _CabFraction;
            float _CabHeight;
            float _WheelRadius;
            float _RearSpace;
            float _Margin;
            float _ShowPile;
            float _CrateCols;
            float _CrateRows;
            float _Pitch;
            float _Roll;
            float _Bob;
            float _Shake;
            float _WheelPhase;
            float _Load;
            float _LoadPulse;
            float _Headlights;
            float _Brake;
            float _DoorOpen;
            float _PreviewAlpha;
            float _PreviewDim;
        CBUFFER_END

        float3 _LightDirection;
        float3 _LightPosition;

        struct Attributes
        {
            float4 positionOS : POSITION;
        };

        struct Varyings
        {
            float4 positionCS : SV_POSITION;
            float3 positionWS : TEXCOORD0;
            float3 positionOS : TEXCOORD1;
        };

        Varyings Vert(Attributes IN)
        {
            Varyings o;
            o.positionWS = TransformObjectToWorld(IN.positionOS.xyz);
            o.positionCS = TransformWorldToHClip(o.positionWS);
            o.positionOS = IN.positionOS.xyz;
            return o;
        }

        // ------------------------------------------------------------
        // Layout (all in meters, origin = bottom centre of the cuboid)
        // ------------------------------------------------------------
        static float gW, gH, gL, gMg, gR, gWW, gXW, gBodyHW, gRr;
        static float gZRear, gZFront, gCabL, gZCabStart, gZCargoEnd;
        static float gYC0, gYTop, gYCab0, gCabTop, gWall;
        static float gZW1, gZW2, gRearLen, gCrate, gBumpD;
        static float3 gP0;
        static float3 gWindN;

        void InitLayout(float3 S)
        {
            gW = S.x; gH = S.y; gL = S.z;
            gMg = max(_Margin * min(gW, gH), _OutlineWidth * gH * 1.3);
            gR = _WheelRadius * gH;
            gWW = gR * 0.4;
            gXW = gW * 0.5 - gMg - gWW;
            gBodyHW = gW * 0.5 - gMg - gWW * 0.5;
            gRr = 0.05 * min(gW, gH);
            gRearLen = _RearSpace * gL;
            gZRear = -gL * 0.5 + gRearLen;
            gZFront = gL * 0.5 - gMg;
            float tl = gZFront - gZRear;
            gCabL = _CabFraction * tl;
            gZCabStart = gZFront - gCabL;
            gZCargoEnd = gZCabStart - 0.012 * tl;
            gYTop = gH - gMg;
            gYC0 = gR * 1.45;
            gYCab0 = gR * 1.1;
            gCabTop = gYTop * _CabHeight;
            gWall = 0.045 * min(gW, gH);
            gZW1 = gZRear + 0.2 * tl;
            gZW2 = gZFront - 0.18 * tl;
            gCrate = min(gW * 0.13, gRearLen * 0.14);
            gBumpD = 0.03 * tl;

            float y0 = gYCab0 + (gCabTop - gYCab0) * 0.52;
            gP0 = float3(0, y0, gZFront - gCabL * 0.04);
            float run = gCabL * 0.5;
            float rise = max(gCabTop - y0, 1e-4);
            gWindN = normalize(float3(0, run, rise));
        }

        // ------------------------------------------------------------
        // SDF helpers
        // ------------------------------------------------------------
        float sdBox(float3 p, float3 b)
        {
            float3 q = abs(p) - b;
            return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
        }

        float sdRBox(float3 p, float3 b, float r)
        {
            return sdBox(p, max(b - r, 0.0001)) - r;
        }

        float sdCylX(float3 p, float r, float h)
        {
            float2 d = float2(length(p.yz) - r, abs(p.x) - h);
            return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
        }

        float2 Opt(float2 a, float d, float id)
        {
            return d < a.x ? float2(d, id) : a;
        }

        float Hash21(float2 p)
        {
            p = frac(p * float2(123.34, 456.21));
            p += dot(p, p + 45.32);
            return frac(p.x * p.y);
        }

        float3 InvRot(float3 v)
        {
            float sp, cp, sr, cr;
            sincos(_Pitch, sp, cp);
            sincos(_Roll, sr, cr);
            float3 a = float3(v.x * cr + v.y * sr, -v.x * sr + v.y * cr, v.z);
            return float3(a.x, a.y * cp - a.z * sp, a.y * sp + a.z * cp);
        }

        float3 BodyPoint(float3 p)
        {
            float t = _Time.y;
            float vib = sin(t * 47.0) * 0.6 + sin(t * 83.0) * 0.4;
            float3 off = float3(sin(t * 61.0) * _Shake * 0.5 * gW, (_Bob + vib * _Shake) * gH, 0);
            return InvRot(p - off);
        }

        static const float3 kPile[6] =
        {
            float3(-0.36, 0, 0.30), float3(-0.19, 0, 0.30),
            float3(-0.36, 0, 0.64), float3(-0.19, 0, 0.64),
            float3(-0.28, 1, 0.30), float3(-0.28, 1, 0.64)
        };

        // ids: 1 cargo, 2 cab, 3 windshield, 4 chassis, 5 wheel, 7 door,
        //      8 ramp, 9 pile crate, 10 inner crate, 11 bumper, 12 interior
        float2 Map(float3 p)
        {
            float3 pb = BodyPoint(p);
            float2 r;

            // wheel arches (carved out of the body)
            float3 pa1 = float3(abs(pb.x) - gXW, pb.y - gR, pb.z - gZW1);
            float3 pa2 = float3(abs(pb.x) - gXW, pb.y - gR, pb.z - gZW2);
            float arch = min(sdCylX(pa1, gR * 1.2, gWW * 1.9), sdCylX(pa2, gR * 1.2, gWW * 1.9));

            // cargo box with an open-able cavity
            float cz = (gZRear + gZCargoEnd) * 0.5;
            float hz = (gZCargoEnd - gZRear) * 0.5;
            float cy = (gYC0 + gYTop) * 0.5;
            float hy = (gYTop - gYC0) * 0.5;
            float dOuter = max(sdRBox(pb - float3(0, cy, cz), float3(gBodyHW, hy, hz), gRr), -arch);
            float cavY0 = gYC0 + gWall * 0.7;
            float cavY1 = gYTop - gWall;
            float cavZ0 = gZRear - 0.1;
            float cavZ1 = gZCargoEnd - gWall;
            float dCav = sdBox(pb - float3(0, (cavY0 + cavY1) * 0.5, (cavZ0 + cavZ1) * 0.5),
                               float3(gBodyHW - gWall, (cavY1 - cavY0) * 0.5, (cavZ1 - cavZ0) * 0.5));
            float dCargo = max(dOuter, -dCav);
            r = (-dCav > dOuter) ? float2(dCargo, 12.0) : float2(dCargo, 1.0);

            // cab with a sloped windshield
            float czb = (gZCabStart + gZFront) * 0.5;
            float hzb = gCabL * 0.5;
            float cyb = (gYCab0 + gCabTop) * 0.5;
            float hyb = (gCabTop - gYCab0) * 0.5;
            float dCabBox = sdRBox(pb - float3(0, cyb, czb), float3(gBodyHW * 0.98, hyb, hzb), gRr * 1.6);
            float dPl = dot(pb - gP0, gWindN);
            float dCab = max(max(dCabBox, dPl), -arch);
            r = Opt(r, dCab, (dPl >= dCabBox) ? 3.0 : 2.0);

            // chassis + front bumper
            float chY0 = gR * 0.55;
            float chY1 = gYC0 + 0.03;
            float dCh = sdBox(pb - float3(0, (chY0 + chY1) * 0.5, (gZRear + gZFront) * 0.5),
                              float3(gBodyHW * 0.72, (chY1 - chY0) * 0.5, (gZFront - gZRear) * 0.5 - 0.02));
            r = Opt(r, dCh, 4.0);
            float dBump = sdRBox(pb - float3(0, gR * 0.85, gZFront - gBumpD),
                                 float3(gBodyHW, gR * 0.28, gBumpD), 0.02);
            r = Opt(r, dBump, 11.0);

            // wheels (do not tilt with the body)
            float3 pw1 = float3(abs(p.x) - gXW, p.y - gR, p.z - gZW1);
            float3 pw2 = float3(abs(p.x) - gXW, p.y - gR, p.z - gZW2);
            float dWheel = min(sdCylX(pw1, gR, gWW), sdCylX(pw2, gR, gWW)) - 0.008;
            r = Opt(r, dWheel, 5.0);

            // roll-up rear door (slides up into the roof)
            float doorT = gWall * 0.7;
            float lift = _DoorOpen * (gYTop - gYC0) * 1.02;
            float3 pd = pb - float3(0, cy + lift, gZRear - doorT * 0.5);
            float dDoor = sdBox(pd, float3(gBodyHW - gWall * 0.3, hy, doorT * 0.5));
            dDoor = max(dDoor, pb.y - gYTop);
            r = Opt(r, dDoor, 7.0);

            // ramp
            float run = gRearLen * 0.85 * saturate(_DoorOpen * 1.3);
            if (run > 0.01)
            {
                float rise = cavY0;
                float l = sqrt(run * run + rise * rise);
                float2 dir = float2(rise, run) / l;
                float2 nrm = float2(run, -rise) / l;
                float2 pr = float2(p.y - rise * 0.5, p.z - (gZRear - run * 0.5));
                float along = dot(pr, dir);
                float across = dot(pr, nrm);
                float rt = gWall * 0.5;
                float dRamp = sdBox(float3(p.x - gW * 0.12, across + rt, along), float3(gW * 0.2, rt, l * 0.5));
                r = Opt(r, dRamp, 8.0);
            }

            // crate pile behind the truck (shrinks as the truck loads)
            if (_ShowPile > 0.5 && gCrate > 0.001)
            {
                int remaining = 6 - (int)floor(_Load * 6.0 + 0.001);
                [unroll]
                for (int k = 0; k < 6; k++)
                {
                    if (k < remaining)
                    {
                        float3 kc = kPile[k];
                        float3 c = float3(kc.x * gW, gCrate * (0.5 + kc.y), gZRear - gRearLen * kc.z);
                        r = Opt(r, sdRBox(p - c, float3(gCrate * 0.5, gCrate * 0.5, gCrate * 0.5), gCrate * 0.08), 9.0);
                    }
                }
            }

            // crates inside the cargo box
            if (_Load > 0.001)
            {
                float cols = max(1.0, floor(_CrateCols + 0.5));
                float rows = max(1.0, floor(_CrateRows + 0.5));
                float2 cs = float2((gBodyHW - gWall) * 2.0 / cols, (gZCargoEnd - gWall - gZRear) / rows);
                float2 q = float2(pb.x + (gBodyHW - gWall), (gZCargoEnd - gWall) - pb.z);
                float2 cell = floor(q / cs);
                if (cell.x >= 0 && cell.y >= 0 && cell.x < cols && cell.y < rows)
                {
                    float idx = cell.y * cols + cell.x;
                    float appear = saturate(_Load * cols * rows - idx);
                    if (appear > 0.001)
                    {
                        float2 lc = (frac(q / cs) - 0.5) * cs;
                        float3 hs = float3(cs.x * 0.42, min(cs.x * 0.38, (cavY1 - cavY0) * 0.45), cs.y * 0.42) * (0.4 + 0.6 * appear);
                        float3 pc = float3(lc.x, pb.y - (cavY0 + hs.y), lc.y);
                        r = Opt(r, sdRBox(pc, hs, 0.01), 10.0);
                    }
                }
            }

            return r;
        }

        float3 CalcNormal(float3 p)
        {
            float e = 0.002 * gH;
            const float2 k = float2(1, -1);
            return normalize(k.xyy * Map(p + k.xyy * e).x +
                             k.yyx * Map(p + k.yyx * e).x +
                             k.yxy * Map(p + k.yxy * e).x +
                             k.xxx * Map(p + k.xxx * e).x);
        }

        // ------------------------------------------------------------
        // Ray set-up and trace
        // ------------------------------------------------------------
        struct TraceResult
        {
            bool hit;
            float3 p;
            float minD;
            float3 S;
            float3 ctr;
            float3 sc;
        };

        float BoxFar(float3 ro, float3 rd, float3 lo, float3 hi)
        {
            rd = float3(abs(rd.x) < 1e-5 ? 1e-5 : rd.x, abs(rd.y) < 1e-5 ? 1e-5 : rd.y, abs(rd.z) < 1e-5 ? 1e-5 : rd.z);
            float3 t1 = (lo - ro) / rd;
            float3 t2 = (hi - ro) / rd;
            float3 tm = max(t1, t2);
            return min(min(tm.x, tm.y), tm.z);
        }

        TraceResult RunTrace(Varyings i, float3 rdWS)
        {
            TraceResult tr;
            float3 ext = max(_BoundsMax.xyz - _BoundsMin.xyz, 1e-4);
            float3 ctr = (_BoundsMax.xyz + _BoundsMin.xyz) * 0.5;
            float3x3 m = (float3x3)GetObjectToWorldMatrix();
            float3 sc = float3(length(mul(m, float3(1, 0, 0))),
                               length(mul(m, float3(0, 1, 0))),
                               length(mul(m, float3(0, 0, 1))));
            float3 S = ext * sc;
            InitLayout(S);

            float3 ro = (i.positionOS - ctr) * sc + float3(0, S.y * 0.5, 0);
            float3 dOS = mul((float3x3)GetWorldToObjectMatrix(), rdWS);
            float3 rd = normalize(dOS * sc);
            float tMax = BoxFar(ro, rd, float3(-S.x * 0.5, 0, -S.z * 0.5), float3(S.x * 0.5, S.y, S.z * 0.5)) + 0.01;

            float eps = 0.0015 * gH;
            float t = 0;
            float minD = 1e5;
            float tMin = 0;
            bool hit = false;

            [loop]
            for (int s = 0; s < 56; s++)
            {
                float d = Map(ro + rd * t).x;
                if (d < minD) { minD = d; tMin = t; }
                if (d < eps) { hit = true; break; }
                t += d * 0.85;
                if (t > tMax) break;
            }

            tr.hit = hit;
            tr.minD = minD;
            tr.p = ro + rd * (hit ? t : tMin);
            tr.S = S;
            tr.ctr = ctr;
            tr.sc = sc;
            return tr;
        }

        float3 TruckToWS(float3 pT, TraceResult tr)
        {
            float3 pOS = (pT - float3(0, tr.S.y * 0.5, 0)) / tr.sc + tr.ctr;
            return TransformObjectToWorld(pOS);
        }

        float3 DirToWS(float3 d)
        {
            float3x3 m = (float3x3)GetObjectToWorldMatrix();
            float3 c0 = normalize(mul(m, float3(1, 0, 0)));
            float3 c1 = normalize(mul(m, float3(0, 1, 0)));
            float3 c2 = normalize(mul(m, float3(0, 0, 1)));
            return normalize(c0 * d.x + c1 * d.y + c2 * d.z);
        }

        float DepthFromCS(float4 cs)
        {
            float d = cs.z / cs.w;
        #if !UNITY_REVERSED_Z
            d = d * 0.5 + 0.5;
        #endif
            return d;
        }

        // ------------------------------------------------------------
        // Painting
        // ------------------------------------------------------------
        float3 Albedo(float id, float3 p, float3 n, out float3 emis, out float spec)
        {
            emis = 0;
            spec = 0;
            float3 pb = BodyPoint(p);
            float3 col = _CargoColor.rgb;
            float side = abs(n.x) > 0.5 ? 1 : 0;
            float front = n.z > 0.5 ? 1 : 0;
            float rear = n.z < -0.5 ? 1 : 0;
            float up = n.y > 0.5 ? 1 : 0;

            if (id < 1.5)
            {
                // cargo box with swoosh stripes
                float u = saturate((gZCargoEnd - pb.z) / max(gZCargoEnd - gZRear, 1e-4));
                float v = saturate((pb.y - gYC0) / max(gYTop - gYC0, 1e-4));
                float s1 = step(0.16 + 0.12 * u, v) * step(v, 0.19 + 0.12 * u + 0.28 * (1.0 - u));
                float s2 = step(0.56 + 0.04 * u, v) * step(v, 0.56 + 0.04 * u + 0.08 * (1.0 - u));
                col = lerp(col, _AccentColor.rgb, side * saturate(s1 + s2));
            }
            else if (id < 2.5)
            {
                // cab: side window, grille, headlights
                col = _AccentColor.rgb;
                float wz = (pb.z - gZCabStart) / gCabL;
                float wy = (pb.y - gYCab0) / (gCabTop - gYCab0);
                float win = side * step(0.12, wz) * step(wz, 0.78) * step(0.5, wy) * step(wy, 0.9);
                col = lerp(col, _GlassColor.rgb * (0.7 + 0.3 * wy), win);
                spec = win;

                float grille = front * step(0.3, wy) * step(wy, 0.62) * step(abs(pb.x), gBodyHW * 0.6);
                col = lerp(col, _ChassisColor.rgb * (0.8 + 0.4 * step(0.5, frac(wy * 18.0))), grille);

                float2 hl = float2(abs(pb.x) - gBodyHW * 0.7, pb.y - (gYCab0 + (gCabTop - gYCab0) * 0.17));
                float lamp = front * (1.0 - smoothstep(gR * 0.18, gR * 0.2, length(hl)));
                col = lerp(col, lerp(float3(0.85, 0.85, 0.8), float3(1, 0.95, 0.7), _Headlights), lamp);
                emis += float3(1, 0.9, 0.55) * lamp * _Headlights * 1.6;
            }
            else if (id < 3.5)
            {
                float k = saturate((pb.y - gYCab0) / (gCabTop - gYCab0));
                col = lerp(_GlassColor.rgb * 0.6, _GlassColor.rgb, k);
                float fr = step(gBodyHW * 0.86, abs(pb.x));
                col = lerp(col, _AccentColor.rgb, fr);
                spec = 1.0 - fr;
            }
            else if (id < 4.5)
            {
                col = _ChassisColor.rgb;
                float chMid = (gR * 0.55 + gYC0 + 0.03) * 0.5;
                float2 rl = float2(abs(pb.x) - gBodyHW * 0.55, pb.y - chMid);
                float lamp = rear * (1.0 - smoothstep(gR * 0.16, gR * 0.19, length(rl)));
                col = lerp(col, float3(0.7, 0.05, 0.05), lamp);
                emis += float3(1, 0.1, 0.05) * lamp * (0.25 + _Brake * 1.5);
            }
            else if (id < 5.5)
            {
                // wheel: tire + spinning hub
                float zc = abs(p.z - gZW1) < abs(p.z - gZW2) ? p.z - gZW1 : p.z - gZW2;
                float3 pw = float3(abs(p.x) - gXW, p.y - gR, zc);
                float rr = length(pw.yz);
                col = _TireColor.rgb;
                if (side > 0.5)
                {
                    float hub = 1.0 - smoothstep(0.57 * gR, 0.6 * gR, rr);
                    float ang = atan2(pw.y, pw.z) - _WheelPhase;
                    float spokes = smoothstep(0.3, 0.6, abs(sin(ang * 2.5)));
                    float3 hubCol = lerp(_HubColor.rgb * 0.55, _HubColor.rgb, spokes);
                    float cap = 1.0 - smoothstep(0.12 * gR, 0.15 * gR, rr);
                    col = lerp(col, hubCol, hub);
                    col = lerp(col, _HubColor.rgb * 1.15, cap);
                    spec = hub * 0.8;
                }
            }
            else if (id < 7.5)
            {
                col = _DoorColor.rgb;
                float rib = step(0.5, frac(pb.y / (gH * 0.045)));
                col *= 1.0 - 0.12 * rib;
            }
            else if (id < 8.5)
            {
                col = _RampColor.rgb;
                col *= 1.0 - 0.2 * step(0.5, frac(p.z / (gR * 0.25)));
            }
            else if (id < 9.5)
            {
                col = _CrateA.rgb * (0.9 + 0.1 * up);
            }
            else if (id < 10.5)
            {
                float cols = max(1.0, floor(_CrateCols + 0.5));
                float rows = max(1.0, floor(_CrateRows + 0.5));
                float2 cs = float2((gBodyHW - gWall) * 2.0 / cols, (gZCargoEnd - gWall - gZRear) / rows);
                float2 q = float2(pb.x + (gBodyHW - gWall), (gZCargoEnd - gWall) - pb.z);
                float2 cell = floor(q / cs);
                float idx = cell.y * cols + cell.x;
                float h = Hash21(float2(idx, 3.0));
                col = h < 0.33 ? _CrateA.rgb : (h < 0.66 ? _CrateB.rgb : _CrateC.rgb);
                float isNew = abs(idx - floor(_Load * cols * rows)) < 0.5 ? 1 : 0;
                col += isNew * _LoadPulse * 0.4;
            }
            else if (id < 11.5)
            {
                col = _BumperColor.rgb;
            }
            else
            {
                col = _InteriorColor.rgb * (0.85 + 0.15 * up);
            }
            return col;
        }
        ENDHLSL

        // ------------------------------------------------------------
        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }
            Cull Back
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite [_ZWrite]

            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH

            struct FragOut
            {
                half4 color : SV_Target;
                float depth : SV_Depth;
            };

            FragOut Frag(Varyings i)
            {
                float3 rdWS = -GetWorldSpaceNormalizeViewDir(i.positionWS);
                TraceResult tr = RunTrace(i, rdWS);

                float3 hitWS = TruckToWS(tr.p, tr);
                float3 nT = CalcNormal(tr.p);
                float3 nWS = DirToWS(nT);
                float fw = length(fwidth(nWS));

                float outlineW = _OutlineWidth * gH;
                bool isOutline = (!tr.hit) && (tr.minD < outlineW);
                if (!tr.hit && !isOutline) clip(-1);

                float3 col;
                if (tr.hit)
                {
                    float id = Map(tr.p).y;
                    float3 emis;
                    float spec;
                    col = Albedo(id, tr.p, nT, emis, spec);

                    float3 vWS = GetWorldSpaceNormalizeViewDir(hitWS);
                    Light ml = GetMainLight(TransformWorldToShadowCoord(hitWS));
                    float lit = dot(nWS, ml.direction) * ml.shadowAttenuation;
                    float band = 0.5 * smoothstep(0.0, 0.04, lit - 0.05) + 0.5 * smoothstep(0.0, 0.04, lit - 0.5);
                    col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), band);

                    float nh = saturate(dot(nWS, normalize(ml.direction + vWS)));
                    col += smoothstep(0.96, 0.97, nh) * spec * _SpecStrength * band;

                    float crease = saturate((fw - 0.12) * 4.0 * _CreaseStrength);
                    col = lerp(col, _OutlineColor.rgb, crease * 0.8);
                    col += emis;
                }
                else
                {
                    col = _OutlineColor.rgb;
                }

                FragOut o;
                o.color = half4(col * _PreviewDim, _PreviewAlpha);
                o.depth = DepthFromCS(TransformWorldToHClip(hitWS));
                return o;
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            ZWrite [_ZWrite]
            ZTest LEqual
            ColorMask 0
            Cull Back

            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex Vert
            #pragma fragment ShadowFrag
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            struct ShadowOut
            {
                half4 color : SV_Target;
                float depth : SV_Depth;
            };

            ShadowOut ShadowFrag(Varyings i)
            {
            #if _CASTING_PUNCTUAL_LIGHT_SHADOW
                float3 rdWS = normalize(i.positionWS - _LightPosition);
                float3 lightDir = normalize(_LightPosition - i.positionWS);
            #else
                float3 rdWS = -_LightDirection;
                float3 lightDir = _LightDirection;
            #endif
                TraceResult tr = RunTrace(i, rdWS);
                if (!tr.hit) clip(-1);

                float3 hitWS = TruckToWS(tr.p, tr);
                float3 nWS = DirToWS(CalcNormal(tr.p));
                float4 cs = TransformWorldToHClip(ApplyShadowBias(hitWS, nWS, lightDir));

                ShadowOut o;
                o.color = 0;
                o.depth = DepthFromCS(cs);
                return o;
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode"="DepthOnly" }
            ZWrite [_ZWrite]
            ColorMask R
            Cull Back

            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex Vert
            #pragma fragment DepthFrag

            struct DepthOut
            {
                half4 color : SV_Target;
                float depth : SV_Depth;
            };

            DepthOut DepthFrag(Varyings i)
            {
                float3 rdWS = -GetWorldSpaceNormalizeViewDir(i.positionWS);
                TraceResult tr = RunTrace(i, rdWS);
                if (!tr.hit) clip(-1);

                DepthOut o;
                o.color = 0;
                o.depth = DepthFromCS(TransformWorldToHClip(TruckToWS(tr.p, tr)));
                return o;
            }
            ENDHLSL
        }
    }
}