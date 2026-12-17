// Toon Plastic Factory - ToonHouse-style soft toon shading (companion to ToonGlassFactory).
// Built-in RP and URP. Put on a standard Unity Cube (scale 1,1,1).
// FRONT = -Z face. Layout (modelled on the reference illustration):
//   * tall HALL at the left with a blue "PLASTIC FACTORY" recycle sign, a hazard-striped garage
//     door, a conveyor carrying blue plastic pellets in, roof fans and blinking roof lights
//   * raised PLATFORM to the right of the hall: orange extruder barrel, pellet hopper,
//     control cabinet, yellow railings and stairs
//   * back-right: silo tanks with blue bands and two arched pipes
//   * bottle CONVEYOR behind the platform with animated bottles
//   * yard: pellet bin, green recycle bin, bollards, forklift with a pallet of bottles, crate
Shader "Custom/ToonPlasticFactory"
{
    Properties
    {
        [Header(Building Colors)]
        _WallColor      ("Hall wall",        Color) = (0.93, 0.88, 0.80, 1)
        _PlinthColor    ("Plinth",           Color) = (0.50, 0.53, 0.63, 1)
        _TrimColor      ("Blue trim",        Color) = (0.22, 0.50, 0.90, 1)
        _FrameColor     ("Window frame / sign border", Color) = (0.98, 0.95, 0.88, 1)
        _GlassColor     ("Window glass",     Color) = (0.40, 0.70, 0.92, 1)
        _RoofColor      ("Roof",             Color) = (0.84, 0.80, 0.74, 1)
        _RoofLipColor   ("Roof edge",        Color) = (0.96, 0.92, 0.84, 1)
        _SignColor      ("Sign board",       Color) = (0.20, 0.52, 0.92, 1)
        _SignLetterColor("Sign symbol/text", Color) = (0.97, 0.97, 1.00, 1)

        [Header(Machinery Colors)]
        _SteelColor     ("Steel",            Color) = (0.50, 0.54, 0.64, 1)
        _DarkColor      ("Dark metal / tyres", Color) = (0.16, 0.17, 0.22, 1)
        _TankColor      ("Tanks and pipes",  Color) = (0.66, 0.70, 0.78, 1)
        _ExtruderColor  ("Extruder (glowing)", Color) = (1.00, 0.52, 0.10, 1)
        _RingColor      ("Extruder rings",   Color) = (0.30, 0.32, 0.38, 1)
        _CabinetColor   ("Control cabinet",  Color) = (0.62, 0.66, 0.74, 1)
        _ConveyorColor  ("Conveyor belt",    Color) = (0.22, 0.23, 0.28, 1)
        _YellowColor    ("Safety yellow",    Color) = (1.00, 0.72, 0.12, 1)
        _LampColor      ("Roof lamps",       Color) = (1.00, 0.82, 0.25, 1)

        [Header(Plastic and Props)]
        _PelletColor    ("Plastic pellets",  Color) = (0.30, 0.65, 1.00, 1)
        _BottleColor    ("Bottle",           Color) = (0.62, 0.82, 1.00, 1)
        _CapColor       ("Bottle cap",       Color) = (0.20, 0.45, 0.92, 1)
        _CrateColor     ("Crates / bins",    Color) = (0.42, 0.48, 0.68, 1)
        _BinGreen       ("Recycle bin",      Color) = (0.28, 0.68, 0.32, 1)
        _WoodColor      ("Pallet wood",      Color) = (0.78, 0.55, 0.34, 1)
        _BaseColor      ("Ground curb",      Color) = (0.68, 0.65, 0.62, 1)
        _YardColor      ("Concrete yard",    Color) = (0.56, 0.56, 0.62, 1)

        [Header(Size)]
        _HallHeight ("Hall height", Range(0.30, 0.42)) = 0.34

        [Header(Details)]
        [Toggle] _Sign        ("Factory sign", Float) = 1
        [Toggle] _Fans        ("Roof fans + lights", Float) = 1
        [Toggle] _HallWindows ("Hall windows", Float) = 1
        [Toggle] _Railings    ("Platform railings", Float) = 1
        [Toggle] _Pipes       ("Tanks and arched pipes", Float) = 1
        [Toggle] _Forklift    ("Forklift + pallet", Float) = 1
        [Toggle] _YardProps   ("Pellet bin, recycle bin, bollards, crate", Float) = 1
        [IntRange] _Bottles   ("Bottles on conveyor", Range(0, 6)) = 5

        [Header(Animation)]
        [Toggle] _Animate ("Animate (fans, conveyors, bottles, glow, lights)", Float) = 1
        _AnimSpeed ("Animation speed", Range(0, 3)) = 1
        [Toggle] _Sparkle ("Plastic sparkle", Float) = 1

        [Header(Soft Toon Shading)]
        _LightYaw   ("Light yaw (degrees)",   Range(0, 360)) = 127
        _LightPitch ("Light pitch (degrees)", Range(5, 90))  = 58
        _ShadowColor ("Shadow tint", Color) = (0.62, 0.64, 0.88, 1)
        _ShadowThreshold ("Shadow threshold", Range(0, 1)) = 0.45
        _ShadowSoftness ("Shadow softness", Range(0.001, 0.5)) = 0.25
        _Gloss ("Gloss", Range(0, 1)) = 0.3
        [Toggle] _SoftShadows ("Cast soft shadows (slower)", Float) = 1
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }

        Pass
        {
            Cull Back
            ZWrite On

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.5
            #include "UnityCG.cginc"

            float4 _WallColor, _PlinthColor, _TrimColor, _FrameColor, _GlassColor;
            float4 _RoofColor, _RoofLipColor, _SignColor, _SignLetterColor;
            float4 _SteelColor, _DarkColor, _TankColor, _ExtruderColor, _RingColor;
            float4 _CabinetColor, _ConveyorColor, _YellowColor, _LampColor;
            float4 _PelletColor, _BottleColor, _CapColor, _CrateColor, _BinGreen, _WoodColor;
            float4 _BaseColor, _YardColor;
            float  _HallHeight;
            float  _Sign, _Fans, _HallWindows, _Railings, _Pipes, _Forklift, _YardProps, _Bottles;
            float  _Animate, _AnimSpeed, _Sparkle;
            float  _LightYaw, _LightPitch;
            float4 _ShadowColor;
            float  _ShadowThreshold, _ShadowSoftness, _Gloss, _SoftShadows;

            static const float BASE_TOP = -0.42;   // top of the ground plate
            static const float HALL_X0 = -0.44;
            static const float HALL_X1 = -0.05;
            static const float HALL_Z0 = -0.18;    // front face of the hall
            static const float HALL_Z1 = 0.30;
            static const float PLAT_H  = 0.10;     // platform height above the ground

            struct appdata { float4 vertex : POSITION; };
            struct v2f
            {
                float4 pos    : SV_POSITION;
                float3 objPos : TEXCOORD0;
            };
            struct FragOut
            {
                float4 color : SV_Target;
                float  depth : SV_Depth;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.objPos = v.vertex.xyz;
                return o;
            }

            // ---------------- Signed distance helpers ----------------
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

            float sdCylX(float3 p, float r, float hh)
            {
                float2 d = float2(length(p.yz) - r, abs(p.x) - hh);
                return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
            }

            float sdEllipsoid(float3 p, float3 r)
            {
                return (length(p / r) - 1.0) * min(r.x, min(r.y, r.z));
            }

            // Upper half of a torus lying in the XY plane (a pipe arch). q is relative to the arch centre.
            float sdArch(float3 q, float R, float r)
            {
                float d = length(float2(length(q.xy) - R, q.z)) - r;
                return max(d, -q.y);
            }

            bool Is(float a, float b)
            {
                return abs(a - b) < 0.5;
            }

            // One bottle standing on y = 0. Returns (distance, material id): 9 body, 10 cap.
            float2 Bottle(float3 q)
            {
                float body = sdRoundBox(q - float3(0, 0.022, 0), float3(0.011, 0.022, 0.011), 0.008);
                float neck = sdRoundBox(q - float3(0, 0.050, 0), float3(0.005, 0.011, 0.005), 0.003);
                float cap  = sdRoundBox(q - float3(0, 0.0635, 0), float3(0.0065, 0.003, 0.0065), 0.0015);
                float db = min(body, neck);
                return (cap < db) ? float2(cap, 10.0) : float2(db, 9.0);
            }

            // A cnt.x * cnt.y grid of bottles centred on q.xz = 0, scaled by sc.
            float2 BottleGrid(float3 q, float2 cnt, float sp, float sc)
            {
                float2 cell = clamp(floor(q.xz / sp + cnt * 0.5), 0.0, cnt - 1.0);
                float2 lq = q.xz - (cell + 0.5 - cnt * 0.5) * sp;
                float2 r = Bottle(float3(lq.x, q.y, lq.y) / sc);
                r.x *= sc;
                return r;
            }

            // Material ids: 0 ground, 1 hall wall, 2 roof, 3 sign, 4 steel, 5 fan housing,
            //   6 extruder, 7 pellets, 8 conveyor belt, 9 bottle, 10 bottle cap, 11 safety yellow,
            //   12 tanks/pipes, 13 dark metal, 14 crate/bin, 15 recycle bin, 16 control cabinet,
            //   17 roof lamp, 18 pallet wood, 19 bollard
            float2 Map(float3 p)
            {
                float hh = _HallHeight;
                float hallTop = BASE_TOP + hh;
                float platTop = BASE_TOP + PLAT_H;
                float hcx = (HALL_X0 + HALL_X1) * 0.5;
                float hcz = (HALL_Z0 + HALL_Z1) * 0.5;
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;

                // ground plate
                float d = sdRoundBox(p - float3(0, -0.46, 0), float3(0.49, 0.04, 0.49), 0.02);
                float id = 0.0;

                // ---------------- hall with garage door ----------------
                float dDoor = sdRoundBox(p - float3(hcx, BASE_TOP + 0.075, -0.11), float3(0.06, 0.075, 0.11), 0.0);
                float dHall = sdRoundBox(p - float3(hcx, BASE_TOP + hh * 0.5, hcz), float3(0.195, hh * 0.5, 0.24), 0.012);
                dHall = max(dHall, -dDoor);
                if (dHall < d) { d = dHall; id = 1.0; }

                float dFr = sdRoundBox(p - float3(hcx, BASE_TOP + 0.088, HALL_Z0 - 0.004), float3(0.078, 0.088, 0.014), 0.005);
                dFr = max(dFr, -dDoor);
                if (dFr < d) { d = dFr; id = 4.0; }

                float dRoofH = sdRoundBox(p - float3(hcx, hallTop + 0.012, hcz), float3(0.21, 0.012, 0.255), 0.006);
                if (dRoofH < d) { d = dRoofH; id = 2.0; }

                if (_Sign > 0.5)
                {
                    float board = sdRoundBox(p - float3(hcx, hallTop - 0.085, HALL_Z0 - 0.006), float3(0.17, 0.062, 0.010), 0.006);
                    if (board < d) { d = board; id = 3.0; }
                }

                if (_Fans > 0.5)
                {
                    float dHouse = sdRoundBox(p - float3(hcx, hallTop + 0.05, 0.12), float3(0.125, 0.026, 0.062), 0.008);
                    if (dHouse < d) { d = dHouse; id = 5.0; }

                    float lx = p.x - hcx;
                    float lc = clamp(round(lx / 0.10), -1.0, 1.0);
                    float dLamp = sdRoundBox(float3(lx - lc * 0.10, p.y - (hallTop + 0.032), p.z - (HALL_Z0 + 0.03)),
                                             float3(0.020, 0.008, 0.012), 0.004);
                    if (dLamp < d) { d = dLamp; id = 17.0; }
                }

                // ---------------- platform, extruder, stairs, railings (bounded) ----------------
                float dBA = sdRoundBox(p - float3(0.13, -0.24, -0.1025), float3(0.18, 0.19, 0.19), 0.0);
                if (dBA < 0.03)
                {
                    float dDeck = sdRoundBox(p - float3(0.125, BASE_TOP + PLAT_H * 0.5, -0.04), float3(0.175, PLAT_H * 0.5, 0.14), 0.008);
                    if (dDeck < d) { d = dDeck; id = 4.0; }

                    for (int st = 0; st < 3; st++)
                    {
                        float topH = PLAT_H - 0.025 * (st + 1);
                        float3 sc = float3(0.235, BASE_TOP + topH * 0.5, -0.18 - 0.0175 - 0.035 * st);
                        float dS = sdRoundBox(p - sc, float3(0.035, topH * 0.5, 0.0175), 0.003);
                        if (dS < d) { d = dS; id = 4.0; }
                    }

                    // extruder barrel (axis along X), base slab and gearbox
                    float dBar = sdCylX(p - float3(0.13, platTop + 0.056, -0.03), 0.052, 0.085);
                    if (dBar < d) { d = dBar; id = 6.0; }
                    float dSlab = sdRoundBox(p - float3(0.13, platTop + 0.010, -0.03), float3(0.10, 0.010, 0.065), 0.003);
                    float dGear = sdRoundBox(p - float3(0.245, platTop + 0.05, -0.03), float3(0.030, 0.045, 0.045), 0.008);
                    float dSt = min(dSlab, dGear);
                    if (dSt < d) { d = dSt; id = 4.0; }

                    // pellet hopper: funnel, rim box and a dome of pellets
                    float fy0 = platTop + 0.10;
                    float fy1 = platTop + 0.215;
                    float rr = lerp(0.016, 0.052, saturate((p.y - fy0) / (fy1 - fy0)));
                    float dFun = max((length(p.xz - float2(0.09, -0.03)) - rr) * 0.85, abs(p.y - (fy0 + fy1) * 0.5) - (fy1 - fy0) * 0.5);
                    float dRim = sdRoundBox(p - float3(0.09, platTop + 0.229, -0.03), float3(0.058, 0.014, 0.058), 0.006);
                    float dHop = min(dFun, dRim);
                    if (dHop < d) { d = dHop; id = 4.0; }
                    float dDome = sdEllipsoid(p - float3(0.09, platTop + 0.243, -0.03), float3(0.050, 0.016, 0.050));
                    if (dDome < d) { d = dDome; id = 7.0; }

                    // control cabinet
                    float dCab = sdRoundBox(p - float3(0.0, platTop + 0.05, -0.12), float3(0.035, 0.05, 0.032), 0.008);
                    if (dCab < d) { d = dCab; id = 16.0; }

                    if (_Railings > 0.5)
                    {
                        // front rail
                        float dRF = min(sdRoundBox(p - float3(0.075, platTop + 0.075, -0.17), float3(0.115, 0.004, 0.004), 0.002),
                                        sdRoundBox(p - float3(0.075, platTop + 0.040, -0.17), float3(0.115, 0.003, 0.003), 0.001));
                        float lx2 = p.x - 0.075;
                        float lc2 = clamp(round(lx2 / 0.058), -2.0, 2.0);
                        dRF = min(dRF, sdRoundBox(float3(lx2 - lc2 * 0.058, p.y - (platTop + 0.0375), p.z + 0.17), float3(0.004, 0.0375, 0.004), 0.002));
                        // right rail
                        float dRR = min(sdRoundBox(p - float3(0.295, platTop + 0.075, -0.04), float3(0.004, 0.004, 0.13), 0.002),
                                        sdRoundBox(p - float3(0.295, platTop + 0.040, -0.04), float3(0.003, 0.003, 0.13), 0.001));
                        float lz2 = p.z + 0.04;
                        float lc3 = clamp(round(lz2 / 0.065), -2.0, 2.0);
                        dRR = min(dRR, sdRoundBox(float3(p.x - 0.295, p.y - (platTop + 0.0375), lz2 - lc3 * 0.065), float3(0.004, 0.0375, 0.004), 0.002));
                        float dRail = min(dRF, dRR);
                        if (dRail < d) { d = dRail; id = 11.0; }
                    }
                }
                else
                {
                    d = min(d, dBA);
                }

                // ---------------- silo tanks and arched pipes (bounded) ----------------
                if (_Pipes > 0.5)
                {
                    float dBB = sdRoundBox(p - float3(0.25, -0.125, 0.33), float3(0.22, 0.305, 0.085), 0.0);
                    if (dBB < 0.03)
                    {
                        float dT2 = sdCylY(p - float3(0.37, BASE_TOP + 0.18, 0.33), 0.065, 0.17) - 0.01;
                        float dT1 = sdCylY(p - float3(0.20, BASE_TOP + 0.23, 0.36), 0.037, 0.222) - 0.008;
                        float dTk = min(dT1, dT2);
                        if (dTk < d) { d = dTk; id = 12.0; }

                        float dP1 = sdCylY(p - float3(0.08, (BASE_TOP + 0.08) * 0.5, 0.36), 0.022, (0.08 - BASE_TOP) * 0.5);
                        float dP2 = sdCylY(p - float3(0.20, 0.055, 0.36), 0.022, 0.025);
                        float dA1 = sdArch(p - float3(0.14, 0.08, 0.36), 0.06, 0.022);
                        float dP3 = sdCylY(p - float3(0.33, -0.035, 0.33), 0.016, 0.035);
                        float dP4 = sdCylY(p - float3(0.41, -0.035, 0.33), 0.016, 0.035);
                        float dA2 = sdArch(p - float3(0.37, 0.0, 0.33), 0.04, 0.016);
                        float dPi = min(min(dP1, dP2), min(dA1, min(dP3, min(dP4, dA2))));
                        if (dPi < d) { d = dPi; id = 12.0; }
                    }
                    else
                    {
                        d = min(d, dBB);
                    }
                }

                // ---------------- bottle conveyor (bounded) ----------------
                float dBC = sdRoundBox(p - float3(0.28, BASE_TOP + 0.09, 0.17), float3(0.19, 0.095, 0.055), 0.0);
                if (dBC < 0.03)
                {
                    float belt = sdRoundBox(p - float3(0.27, BASE_TOP + 0.045, 0.17), float3(0.175, 0.012, 0.030), 0.004);
                    if (belt < d) { d = belt; id = 8.0; }
                    float frame = sdRoundBox(p - float3(0.27, BASE_TOP + 0.020, 0.17), float3(0.170, 0.020, 0.022), 0.003);
                    if (frame < d) { d = frame; id = 13.0; }

                    float gOut = sdRoundBox(p - float3(0.45, BASE_TOP + 0.07, 0.17), float3(0.018, 0.07, 0.048), 0.008);
                    float gIn  = sdRoundBox(p - float3(0.45, BASE_TOP + 0.055, 0.17), float3(0.03, 0.045, 0.03), 0.0);
                    float dGate = max(gOut, -gIn);
                    if (dGate < d) { d = dGate; id = 4.0; }

                    float nB = floor(_Bottles + 0.5);
                    [loop]
                    for (int b = 0; b < 6; b++)
                    {
                        if (b < nB)
                        {
                            float f = frac(b / max(nB, 1.0) + tm * 0.06);
                            float bx = 0.12 + f * 0.29;
                            float2 bt = Bottle((p - float3(bx, BASE_TOP + 0.057, 0.17)) / 1.2);
                            bt.x *= 1.2;
                            if (bt.x < d) { d = bt.x; id = bt.y; }
                        }
                    }
                }
                else
                {
                    d = min(d, dBC);
                }

                // ---------------- forklift with pallet of bottles (bounded) ----------------
                if (_Forklift > 0.5)
                {
                    float fx = 0.33;
                    float dBD = sdRoundBox(p - float3(fx, BASE_TOP + 0.06, -0.325), float3(0.06, 0.065, 0.10), 0.0);
                    if (dBD < 0.03)
                    {
                        float3 q = p - float3(fx, BASE_TOP, 0.0);

                        float dBody = sdRoundBox(q - float3(0, 0.032, -0.285), float3(0.032, 0.020, 0.042), 0.006);
                        float dCw   = sdRoundBox(q - float3(0, 0.040, -0.245), float3(0.030, 0.026, 0.012), 0.005);
                        float dY = min(dBody, dCw);
                        if (dY < d) { d = dY; id = 11.0; }

                        float dRf   = sdRoundBox(q - float3(0, 0.103, -0.285), float3(0.034, 0.003, 0.034), 0.002);
                        float dPost = sdRoundBox(float3(abs(q.x) - 0.028, q.y - 0.077, abs(q.z + 0.285) - 0.025), float3(0.002, 0.026, 0.002), 0.001);
                        float dMast = sdRoundBox(float3(abs(q.x) - 0.022, q.y - 0.06, q.z + 0.335), float3(0.004, 0.05, 0.004), 0.001);
                        float dMb   = sdRoundBox(q - float3(0, 0.108, -0.335), float3(0.026, 0.004, 0.004), 0.001);
                        float dWh   = sdCylX(float3(abs(q.x) - 0.036, q.y - 0.014, abs(q.z + 0.28) - 0.02), 0.014, 0.006);
                        float dDk = min(min(dRf, dPost), min(dMast, min(dMb, dWh)));
                        if (dDk < d) { d = dDk; id = 13.0; }

                        float dFork = sdRoundBox(float3(abs(q.x) - 0.016, q.y - 0.007, q.z + 0.372), float3(0.005, 0.004, 0.032), 0.001);
                        if (dFork < d) { d = dFork; id = 4.0; }
                        float dPal = sdRoundBox(q - float3(0, 0.018, -0.372), float3(0.036, 0.010, 0.034), 0.002);
                        if (dPal < d) { d = dPal; id = 18.0; }

                        float2 pb = BottleGrid(q - float3(0, 0.028, -0.372), float2(3.0, 2.0), 0.024, 1.1);
                        if (pb.x < d) { d = pb.x; id = pb.y; }
                    }
                    else
                    {
                        d = min(d, dBD);
                    }
                }

                // ---------------- yard props ----------------
                if (_YardProps > 0.5)
                {
                    // pellet conveyor leaving the garage door, rails and a leg block
                    float dBelt = sdRoundBox(p - float3(hcx, BASE_TOP + 0.060, -0.15), float3(0.040, 0.008, 0.12), 0.004);
                    if (dBelt < d) { d = dBelt; id = 8.0; }
                    float dRl = sdRoundBox(float3(abs(p.x - hcx) - 0.044, p.y - (BASE_TOP + 0.066), p.z + 0.15), float3(0.004, 0.014, 0.12), 0.002);
                    if (dRl < d) { d = dRl; id = 4.0; }
                    float dLeg = sdRoundBox(p - float3(hcx, BASE_TOP + 0.03, -0.24), float3(0.03, 0.03, 0.008), 0.002);
                    if (dLeg < d) { d = dLeg; id = 13.0; }

                    // pellet bin with a heap of pellets
                    float dBin = sdRoundBox(p - float3(hcx, BASE_TOP + 0.035, -0.33), float3(0.075, 0.035, 0.045), 0.008);
                    if (dBin < d) { d = dBin; id = 14.0; }
                    float dHeap = sdEllipsoid(p - float3(hcx, BASE_TOP + 0.07, -0.33), float3(0.062, 0.018, 0.036));
                    if (dHeap < d) { d = dHeap; id = 7.0; }

                    // green recycle bin
                    float dGr = min(sdRoundBox(p - float3(-0.405, BASE_TOP + 0.04, -0.22), float3(0.030, 0.04, 0.026), 0.005),
                                    sdRoundBox(p - float3(-0.405, BASE_TOP + 0.085, -0.22), float3(0.033, 0.005, 0.029), 0.003));
                    if (dGr < d) { d = dGr; id = 15.0; }

                    // bollards
                    for (int bi = 0; bi < 3; bi++)
                    {
                        float2 bp = (bi == 0) ? float2(-0.43, -0.40) : ((bi == 1) ? float2(-0.10, -0.44) : float2(0.12, -0.44));
                        float3 bq = p - float3(bp.x, BASE_TOP, bp.y);
                        float dBo = min(sdCylY(bq - float3(0, 0.025, 0), 0.015, 0.025), length(bq - float3(0, 0.05, 0)) - 0.015);
                        if (dBo < d) { d = dBo; id = 19.0; }
                    }

                    // crate full of bottles
                    float dCr = sdRoundBox(p - float3(0.405, BASE_TOP + 0.045, -0.13), float3(0.055, 0.045, 0.055), 0.006);
                    if (dCr < d) { d = dCr; id = 14.0; }
                    float dBcr = sdRoundBox(p - float3(0.405, BASE_TOP + 0.12, -0.13), float3(0.05, 0.04, 0.05), 0.0);
                    if (dBcr < 0.02)
                    {
                        float2 cb = BottleGrid(p - float3(0.405, BASE_TOP + 0.09, -0.13), float2(2.0, 2.0), 0.032, 1.0);
                        if (cb.x < d) { d = cb.x; id = cb.y; }
                    }
                    else
                    {
                        d = min(d, dBcr);
                    }
                }

                return float2(d, id);
            }

            float3 CalcNormal(float3 p)
            {
                float2 e = float2(1.0, -1.0) * 0.0008;
                return normalize(
                    e.xyy * Map(p + e.xyy).x +
                    e.yyx * Map(p + e.yyx).x +
                    e.yxy * Map(p + e.yxy).x +
                    e.xxx * Map(p + e.xxx).x);
            }

            float CalcAO(float3 p, float3 n)
            {
                float occ = 0.0;
                float sca = 1.0;
                [unroll]
                for (int i = 0; i < 4; i++)
                {
                    float h = 0.01 + 0.04 * i;
                    float d = Map(p + n * h).x;
                    occ += (h - d) * sca;
                    sca *= 0.8;
                }
                return saturate(1.0 - 4.0 * occ);
            }

            float SoftShadow(float3 ro, float3 rd)
            {
                float res = 1.0;
                float t = 0.015;
                [loop]
                for (int i = 0; i < 28; i++)
                {
                    float h = Map(ro + rd * t).x;
                    res = min(res, 10.0 * h / t);
                    t += clamp(h, 0.01, 0.08);
                    if (res < 0.001 || t > 0.9) break;
                }
                res = saturate(res);
                return res * res * (3.0 - 2.0 * res);
            }

            float3 LightDirWS()
            {
                float yaw = radians(_LightYaw);
                float pit = radians(_LightPitch);
                return float3(cos(pit) * sin(yaw), sin(pit), cos(pit) * cos(yaw));
            }

            // Rectangular 4-pane window centred at lp = (0,0), half size hs
            void ApplyWindow(inout float3 col, float2 lp, float2 hs)
            {
                float2 q = abs(lp) - hs;
                float m = max(q.x, q.y);
                if (m < 0.0)
                {
                    bool frame = m > -0.007;
                    bool bar = abs(lp.x) < 0.0035;
                    float3 g = _GlassColor.rgb;
                    if (abs((lp.x - lp.y) - hs.x * 0.5) < 0.006)
                        g = lerp(g, float3(1, 1, 1), 0.5);
                    col = (frame || bar) ? _FrameColor.rgb : g;
                }
            }

            // Recycle-style ring: three arrow arcs with tapered heads. q is relative to the symbol centre.
            float RecycleMask(float2 q, float R, float th)
            {
                float a = atan2(q.y, q.x) * 0.15915494 + 0.5;
                float seg = frac(a * 3.0);
                float w = th;
                if (seg > 0.78) w = th * 2.1 * (1.0 - (seg - 0.78) / 0.22);
                if (seg < 0.10) w = 0.0;
                return (abs(length(q) - R) < w) ? 1.0 : 0.0;
            }

            // Blocky stylised lettering: a row of `cells` letters, each cw wide, hy half-height.
            float TextRow(float2 q, float cells, float cw, float hy, float seed)
            {
                if (q.x < 0.0 || q.x > cells * cw || abs(q.y) > hy) return 0.0;
                float ci = floor(q.x / cw);
                float u = frac(q.x / cw);
                float v = q.y / hy;
                float rv = frac(sin((ci + seed) * 12.9898) * 43758.5453);
                bool lstem = (u > 0.16 && u < 0.38);
                bool rstem = (u > 0.62 && u < 0.84 && rv > 0.35);
                bool topb  = (u > 0.16 && u < 0.84 && abs(v) > 0.62 && rv > 0.2);
                bool midb  = (u > 0.16 && u < 0.84 && abs(v) < 0.22 && rv > 0.5);
                return (lstem || rstem || topb || midb) ? 1.0 : 0.0;
            }

            FragOut frag(v2f i)
            {
                float3 ro = i.objPos;
                float3 camObj = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                float3 rd = normalize(ro - camObj);
                if (unity_OrthoParams.w > 0.5)
                {
                    float3 fwdWorld = -UNITY_MATRIX_V[2].xyz;
                    rd = normalize(mul((float3x3)unity_WorldToObject, fwdWorld));
                }

                float t = 0.0;
                float2 h = float2(1.0, 0.0);
                bool hit = false;
                [loop]
                for (int k = 0; k < 128; k++)
                {
                    float3 pp = ro + rd * t;
                    if (any(abs(pp) > 0.505)) break;
                    h = Map(pp);
                    if (h.x < 0.0007) { hit = true; break; }
                    t += h.x;
                }
                if (!hit) discard;

                float3 p = ro + rd * t;
                float id = h.y;
                float3 n = CalcNormal(p);

                float3 nW = UnityObjectToWorldNormal(n);
                float3 L = normalize(LightDirWS());
                float3 V = normalize(UnityObjectToWorldDir(-rd));

                // building dimensions (same formulas as Map)
                float hh = _HallHeight;
                float hallTop = BASE_TOP + hh;
                float platTop = BASE_TOP + PLAT_H;
                float hcx = (HALL_X0 + HALL_X1) * 0.5;
                float tm = (_Animate > 0.5) ? _Time.y * _AnimSpeed : 0.0;
                float pulse = (_Animate > 0.5) ? (0.85 + 0.15 * sin(tm * 3.0)) : 1.0;
                float y = p.y;
                float yy = y - BASE_TOP;

                float3 col = _BaseColor.rgb;
                float3 emis = float3(0, 0, 0);
                float sparkle = 0.0;
                float glossMul = 1.0;

                // ---------------- ground plate ----------------
                if (Is(id, 0.0))
                {
                    col = _BaseColor.rgb;
                    if (n.y > 0.5)
                    {
                        bool onYard = abs(p.x) < 0.455 && abs(p.z) < 0.455;
                        if (onYard)
                        {
                            col = _YardColor.rgb;
                            float gx = abs(frac(p.x * 4.0) - 0.5);
                            float gz = abs(frac(p.z * 4.0) - 0.5);
                            if (gx > 0.485 || gz > 0.485) col *= 0.9;

                            // yellow lane lines
                            if (abs(p.z + 0.44) < 0.006 && p.x > -0.40 && p.x < 0.45 && frac(p.x * 9.0) < 0.6) col = _YellowColor.rgb;
                            if (abs(p.x + 0.445) < 0.005 && p.z < -0.22 && p.z > -0.43) col = _YellowColor.rgb;
                            // white zebra parking bay
                            if (p.x > -0.13 && p.x < 0.08 && p.z > -0.40 && p.z < -0.30 && frac((p.x + p.z) * 10.0) < 0.5)
                                col = lerp(col, float3(0.95, 0.93, 0.88), 0.85);
                            // dark floor inside the garage tunnel
                            if (abs(p.x - hcx) < 0.062 && p.z > HALL_Z0 && p.z < 0.0) col *= 0.4;
                        }
                    }
                }
                // ---------------- hall wall ----------------
                else if (Is(id, 1.0))
                {
                    bool isFront = n.z < -0.7;
                    bool isLeft = n.x < -0.7;
                    col = _WallColor.rgb;
                    if (yy < 0.03) col = _PlinthColor.rgb;
                    else if (yy > 0.175 && yy < 0.205) col = _TrimColor.rgb;
                    else if (yy > hh - 0.03) col = _TrimColor.rgb;

                    // garage tunnel interior
                    if (abs(p.x - hcx) < 0.063 && yy < 0.153 && p.z > HALL_Z0 + 0.004)
                        col = _DarkColor.rgb * 0.8;

                    if (_HallWindows > 0.5)
                    {
                        if (isFront)
                        {
                            float wcx = (p.x < hcx) ? -0.385 : -0.108;
                            ApplyWindow(col, float2(p.x - wcx, yy - 0.12), float2(0.022, 0.020));
                        }
                        if (isLeft)
                        {
                            float zc = clamp(floor((p.z - HALL_Z0) / 0.16), 0.0, 2.0);
                            float wcz = HALL_Z0 + 0.08 + 0.16 * zc;
                            float wy = (yy < 0.19) ? 0.11 : 0.235;
                            ApplyWindow(col, float2(p.z - wcz, yy - wy), float2(0.028, 0.020));
                        }
                    }
                }
                // ---------------- roofs ----------------
                else if (Is(id, 2.0))
                {
                    col = _RoofColor.rgb;
                    if (n.y < -0.5) col *= 0.65;
                    else if (abs(n.y) < 0.5) col = _RoofLipColor.rgb;
                    else
                    {
                        float gx = abs(frac(p.x * 6.0) - 0.5);
                        float gz = abs(frac(p.z * 6.0) - 0.5);
                        if (gx > 0.48 || gz > 0.48) col *= 0.92;
                    }
                }
                // ---------------- sign board: recycle symbol + PLASTIC / FACTORY ----------------
                else if (Is(id, 3.0))
                {
                    col = _SignColor.rgb;
                    if (n.z < -0.7)
                    {
                        float2 sp = float2(p.x - hcx, y - (hallTop - 0.085));
                        float edge = min(0.164 - abs(sp.x), 0.056 - abs(sp.y));
                        if (edge < 0.007) col = _FrameColor.rgb;

                        if (RecycleMask(sp - float2(-0.112, 0.0), 0.033, 0.0075) > 0.5) col = _SignLetterColor.rgb;

                        float2 tq = sp - float2(-0.06, 0.0);
                        float t1 = TextRow(tq - float2(0.0, 0.0225), 7.0, 0.0305, 0.0105, 1.0);
                        float t2 = TextRow(tq - float2(0.0, -0.0225), 7.0, 0.0305, 0.0105, 9.0);
                        if (t1 + t2 > 0.5) col = _SignLetterColor.rgb;
                    }
                    else
                    {
                        col *= 0.85;
                    }
                }
                // ---------------- steel (platform, frames, funnel, stairs) ----------------
                else if (Is(id, 4.0))
                {
                    col = _SteelColor.rgb;
                    if (n.y > 0.7)
                    {
                        float gx = abs(frac(p.x * 10.0) - 0.5);
                        float gz = abs(frac(p.z * 10.0) - 0.5);
                        col *= 1.08;
                        if (gx > 0.47 || gz > 0.47) col *= 0.88;
                    }
                    // hazard stripes on the garage-door lintel
                    if (n.z < -0.7 && p.z < HALL_Z0 && abs(p.x - hcx) < 0.08 && yy > 0.15)
                        col = (frac((p.x + y) * 14.0) < 0.5) ? _YellowColor.rgb : _DarkColor.rgb;
                    // blue stripe on the bottle conveyor gate
                    if (p.x > 0.43 && p.z > 0.1 && yy > 0.11 && yy < 0.125) col = _TrimColor.rgb;
                }
                // ---------------- fan housing with spinning fans ----------------
                else if (Is(id, 5.0))
                {
                    col = _SteelColor.rgb;
                    if (n.y > 0.7)
                    {
                        float lx = p.x - hcx;
                        float fcx = (lx > 0.0) ? 0.06 : -0.06;
                        float2 fv = float2(lx - fcx, p.z - 0.12);
                        float r = length(fv);
                        if (r < 0.046)
                        {
                            float ang = atan2(fv.y, fv.x) + tm * ((lx > 0.0) ? 7.0 : -7.0);
                            float blade = step(0.5, frac(ang * 0.15915494 * 5.0));
                            col = lerp(_DarkColor.rgb, _SteelColor.rgb * 0.8, blade);
                            if (r > 0.040) col = _DarkColor.rgb * 0.7;
                            if (r < 0.008) col = _SteelColor.rgb;
                        }
                    }
                }
                // ---------------- extruder barrel ----------------
                else if (Is(id, 6.0))
                {
                    col = _ExtruderColor.rgb;
                    float along = (p.x - 0.045) / 0.17;
                    float ring = abs(frac(along * 4.0) - 0.5);
                    float heat = 1.0;
                    if (ring > 0.44) { col = _RingColor.rgb; heat = 0.0; }
                    if (abs(n.x) > 0.7) { col = _RingColor.rgb; heat = 0.0; }
                    emis += _ExtruderColor.rgb * heat * 0.30 * pulse;
                }
                // ---------------- plastic pellets ----------------
                else if (Is(id, 7.0))
                {
                    col = _PelletColor.rgb;
                    glossMul = 2.4;
                    if (_Sparkle > 0.5)
                    {
                        float3 cell = floor(p * 70.0);
                        float hs = frac(sin(dot(cell, float3(12.9898, 78.233, 37.719))) * 43758.5453);
                        sparkle = step(0.975, hs) * (0.5 + 0.5 * sin(tm * 5.0 + hs * 100.0));
                    }
                }
                // ---------------- conveyor belts ----------------
                else if (Is(id, 8.0))
                {
                    col = _ConveyorColor.rgb;
                    if (n.y > 0.5)
                    {
                        if (p.z > 0.1)
                        {
                            float stripe = step(0.5, frac(p.x * 16.0 - tm * 0.8));
                            col = lerp(_ConveyorColor.rgb, _ConveyorColor.rgb * 1.6, stripe);
                        }
                        else
                        {
                            float stripe = step(0.5, frac(p.z * 14.0 - tm * 0.8));
                            col = lerp(_ConveyorColor.rgb, _ConveyorColor.rgb * 1.5, stripe);
                            // pellets riding the belt into the factory
                            float2 g = float2(p.x * 60.0, p.z * 60.0 - tm * 3.43);
                            float2 gc = floor(g);
                            float2 gf = frac(g) - 0.5;
                            float hs = frac(sin(dot(gc, float2(12.9898, 78.233))) * 43758.5453);
                            if (hs > 0.55 && length(gf) < 0.32 && abs(p.x - hcx) < 0.036)
                            {
                                col = _PelletColor.rgb;
                                glossMul = 2.0;
                            }
                        }
                    }
                }
                // ---------------- bottle ----------------
                else if (Is(id, 9.0))
                {
                    col = lerp(_BottleColor.rgb, float3(1, 1, 1), 0.15 + 0.25 * saturate(n.y));
                    glossMul = 2.6;
                }
                // ---------------- bottle cap ----------------
                else if (Is(id, 10.0))
                {
                    col = _CapColor.rgb;
                    glossMul = 1.6;
                }
                // ---------------- safety yellow (rails, forklift) ----------------
                else if (Is(id, 11.0))
                {
                    col = _YellowColor.rgb;
                }
                // ---------------- tanks and pipes ----------------
                else if (Is(id, 12.0))
                {
                    col = _TankColor.rgb;
                    if (n.y > 0.7) col = _SteelColor.rgb;
                    bool band = (y > -0.235 && y < -0.215)
                             || (y > 0.045 && y < 0.062)
                             || (y > -0.045 && y < -0.032 && p.x > 0.28)
                             || (yy < 0.03 && p.x < 0.15);
                    if (band) col = _TrimColor.rgb;
                    if (yy < 0.03 && p.x >= 0.15) col = _SteelColor.rgb;
                }
                // ---------------- dark metal (tyres, mast, belt frames) ----------------
                else if (Is(id, 13.0))
                {
                    col = _DarkColor.rgb;
                }
                // ---------------- crates / bins ----------------
                else if (Is(id, 14.0))
                {
                    col = _CrateColor.rgb;
                    col *= lerp(0.88, 1.0, step(0.15, frac(yy * 16.0)));
                    if (n.y > 0.7) col *= 1.1;
                }
                // ---------------- green recycle bin ----------------
                else if (Is(id, 15.0))
                {
                    col = _BinGreen.rgb;
                    if (yy > 0.078) col *= 0.8;
                    if (n.z < -0.7)
                    {
                        float2 rq = float2(p.x + 0.405, yy - 0.04);
                        if (RecycleMask(rq, 0.014, 0.0035) > 0.5) col = float3(0.96, 0.98, 0.95);
                    }
                }
                // ---------------- control cabinet ----------------
                else if (Is(id, 16.0))
                {
                    col = _CabinetColor.rgb;
                    if (n.z < -0.7)
                    {
                        float2 cq = float2(p.x, y - (platTop + 0.05));
                        if (cq.y > 0.034) col = _ExtruderColor.rgb;

                        float2 sq = abs(cq - float2(0.0, 0.004)) - float2(0.022, 0.019);
                        if (max(sq.x, sq.y) < 0.0)
                        {
                            col = float3(0.20, 0.50, 0.62);
                            float2 bq = cq - float2(0.0, 0.004);
                            float bb = sdBox2(bq - float2(0.0, -0.003), float2(0.006, 0.011));
                            float bn = sdBox2(bq - float2(0.0, 0.0125), float2(0.0025, 0.004));
                            if (min(bb, bn) < 0.0) col = _BottleColor.rgb;
                        }
                        if (length(cq - float2(-0.014, -0.035)) < 0.0065)
                        {
                            col = float3(0.2, 0.9, 0.3);
                            emis += float3(0.2, 0.9, 0.3) * 0.5 * pulse;
                        }
                        if (length(cq - float2(0.014, -0.035)) < 0.0065)
                        {
                            col = float3(1.0, 0.6, 0.15);
                            emis += float3(1.0, 0.6, 0.15) * 0.5 * pulse;
                        }
                    }
                }
                // ---------------- roof lamps (blink) ----------------
                else if (Is(id, 17.0))
                {
                    col = _LampColor.rgb;
                    float blink = (_Animate > 0.5) ? (0.6 + 0.4 * step(0.0, sin(tm * 4.0))) : 1.0;
                    emis += _LampColor.rgb * 0.6 * blink;
                }
                // ---------------- pallet ----------------
                else if (Is(id, 18.0))
                {
                    col = _WoodColor.rgb;
                    col *= lerp(0.8, 1.0, step(0.2, frac(p.x * 22.0)));
                }
                // ---------------- bollards ----------------
                else
                {
                    col = _YellowColor.rgb;
                    if (yy < 0.014) col = _DarkColor.rgb;
                    else if (yy > 0.026 && yy < 0.034) col = _DarkColor.rgb;
                    else if (yy > 0.045) col = float3(0.88, 0.84, 0.74);
                }

                // ---------------- soft toon lighting ----------------
                float3 Lo = normalize(mul((float3x3)unity_WorldToObject, L));
                float shadow = 1.0;
                if (_SoftShadows > 0.5)
                    shadow = SoftShadow(p + n * 0.004, Lo);
                float ao = CalcAO(p, n);

                float ndl = dot(nW, L) * 0.5 + 0.5;
                float lit = smoothstep(_ShadowThreshold - _ShadowSoftness,
                                       _ShadowThreshold + _ShadowSoftness, ndl) * shadow;

                col *= lerp(_ShadowColor.rgb, float3(1, 1, 1), lit);
                col *= lerp(0.6, 1.0, ao);

                float spec = pow(saturate(dot(nW, normalize(L + V))), 48.0) * _Gloss * glossMul * lit;
                float specMask = (Is(id, 0.0) || Is(id, 1.0) || Is(id, 2.0)) ? 0.25 : 1.0;
                col += spec * specMask;

                col += emis;               // glow ignores the light
                col += sparkle * 0.9;      // plastic sparkle

                // write depth of the real hit point
                float4 clip = mul(UNITY_MATRIX_VP, mul(unity_ObjectToWorld, float4(p, 1.0)));
                float z = clip.z / clip.w;
                z = (UNITY_NEAR_CLIP_VALUE < 0.0) ? (z * 0.5 + 0.5) : z;

                FragOut o;
                o.color = float4(col, 1.0);
                o.depth = z;
                return o;
            }
            ENDCG
        }
    }

    Fallback Off
}