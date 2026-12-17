Shader "Recycle/CartoonRecycledFabric"
{
    Properties
    {
        [Header(Cartoon Fabric Colors)]
        _FabricColor ("Fabric Base Color", Color) = (0.16, 0.42, 0.62, 1)
        _LightThreadColor ("Raised Thread Color", Color) = (0.34, 0.62, 0.78, 1)
        _ShadowColor ("Toon Shadow Color", Color) = (0.07, 0.20, 0.32, 1)
        _FoldColor ("Fold Color", Color) = (0.09, 0.29, 0.43, 1)

        [Header(Fabric Texture)]
        _WeaveScale ("Weave Scale", Range(8, 180)) = 58
        _ThreadWidth ("Thread Width", Range(0.25, 0.95)) = 0.68
        _WeaveStrength ("Weave Contrast", Range(0, 1)) = 0.42
        _FiberStrength ("Fiber Detail", Range(0, 1)) = 0.20
        _FiberScale ("Fiber Frequency", Range(20, 300)) = 115
        _TriplanarSharpness ("Triplanar Sharpness", Range(1, 12)) = 5

        [Header(Cartoon Lighting)]
        _ToonSteps ("Toon Shadow Steps", Range(2, 5)) = 3
        _ShadowStrength ("Shadow Strength", Range(0, 1)) = 0.72
        _RimStrength ("Soft Rim Light", Range(0, 1)) = 0.18

        [Header(Soft Fabric Shape)]
        _ShapeSoftness ("Rounded Shape", Range(0, 0.45)) = 0.20
        _FoldStrength ("Fabric Folds", Range(0, 0.25)) = 0.075
        _SagAmount ("Soft Sag", Range(0, 0.25)) = 0.07
        _DeformFrequency ("Fold Frequency", Range(1, 12)) = 5
    }

    SubShader
    {
        Tags
        {
            "RenderPipeline"="UniversalPipeline"
            "RenderType"="Opaque"
            "Queue"="Geometry"
        }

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
            #pragma multi_compile_fragment _ _SHADOWS_SOFT

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _FabricColor;
                half4 _LightThreadColor;
                half4 _ShadowColor;
                half4 _FoldColor;
                float _WeaveScale;
                float _ThreadWidth;
                float _WeaveStrength;
                float _FiberStrength;
                float _FiberScale;
                float _TriplanarSharpness;
                float _ToonSteps;
                float _ShadowStrength;
                float _RimStrength;
                float _ShapeSoftness;
                float _FoldStrength;
                float _SagAmount;
                float _DeformFrequency;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 positionOS : TEXCOORD1;
                float3 normalWS : TEXCOORD2;
                float3 normalOS : TEXCOORD3;
            };

            float Hash31(float3 p)
            {
                p = frac(p * 0.1031);
                p += dot(p, p.yzx + 33.33);
                return frac((p.x + p.y) * p.z);
            }

            float Noise3(float3 p)
            {
                float3 i = floor(p);
                float3 f = frac(p);
                f = f * f * (3.0 - 2.0 * f);
                float n000 = Hash31(i + float3(0,0,0));
                float n100 = Hash31(i + float3(1,0,0));
                float n010 = Hash31(i + float3(0,1,0));
                float n110 = Hash31(i + float3(1,1,0));
                float n001 = Hash31(i + float3(0,0,1));
                float n101 = Hash31(i + float3(1,0,1));
                float n011 = Hash31(i + float3(0,1,1));
                float n111 = Hash31(i + float3(1,1,1));
                float x00 = lerp(n000, n100, f.x);
                float x10 = lerp(n010, n110, f.x);
                float x01 = lerp(n001, n101, f.x);
                float x11 = lerp(n011, n111, f.x);
                return lerp(lerp(x00, x10, f.y), lerp(x01, x11, f.y), f.z);
            }

            float2 FabricWeave(float2 p)
            {
                float2 cell = floor(p);
                float2 local = frac(p);
                float warp = 1.0 - smoothstep(_ThreadWidth * 0.5 - 0.08, _ThreadWidth * 0.5, abs(local.x - 0.5));
                float weft = 1.0 - smoothstep(_ThreadWidth * 0.5 - 0.08, _ThreadWidth * 0.5, abs(local.y - 0.5));
                float crossing = fmod(cell.x + cell.y, 2.0);
                float thread = lerp(warp, weft, crossing);
                float raised = lerp(0.78, 1.18, thread);
                float fibers = sin(p.x * 2.1 + sin(p.y * 0.7)) * 0.5 + 0.5;
                return float2(raised, fibers);
            }

            float3 TriplanarFabric(float3 p, float3 n)
            {
                float3 blend = pow(abs(n), _TriplanarSharpness);
                blend /= max(blend.x + blend.y + blend.z, 0.0001);

                float2 uvX = p.zy * _WeaveScale * 0.035;
                float2 uvY = p.xz * _WeaveScale * 0.035;
                float2 uvZ = p.xy * _WeaveScale * 0.035;

                float2 x = FabricWeave(uvX);
                float2 y = FabricWeave(uvY);
                float2 z = FabricWeave(uvZ);
                float weave = x.x * blend.x + y.x * blend.y + z.x * blend.z;
                float fiber = x.y * blend.x + y.y * blend.y + z.y * blend.z;
                float fineNoise = Noise3(p * _FiberScale * 0.035) - 0.5;
                return float3(weave, fiber, fineNoise);
            }

            // Softens the silhouette and adds broad cloth-like ripples.
            // Use a subdivided cube/mesh: a default Unity cube has too few vertices for smooth deformation.
            float3 DeformFabric(float3 p, float3 n)
            {
                float3 rounded = p;
                float maxAxis = max(max(abs(p.x), abs(p.y)), abs(p.z));
                float3 sphereDir = normalize(p + 0.0001);
                float3 roundedPos = sphereDir * maxAxis;
                rounded = lerp(p, roundedPos, _ShapeSoftness);

                float waveA = sin((p.x + p.z * 0.55) * _DeformFrequency + p.y * 2.0);
                float waveB = sin((p.z - p.x * 0.4) * (_DeformFrequency * 0.63) - p.y * 3.0);
                float folds = (waveA * 0.6 + waveB * 0.4) * _FoldStrength;
                float sag = (1.0 - saturate(p.y + 0.5)) * (0.5 + 0.5 * sin(p.x * 4.0 + p.z * 3.0)) * _SagAmount;
                return rounded + n * (folds - sag);
            }

            Varyings Vert(Attributes input)
            {
                Varyings output;
                float3 p = input.positionOS.xyz;
                float3 n = normalize(input.normalOS);
                float3 deformed = DeformFabric(p, n);
                VertexPositionInputs pos = GetVertexPositionInputs(deformed);
                output.positionCS = pos.positionCS;
                output.positionWS = pos.positionWS;
                output.positionOS = deformed;
                output.normalWS = TransformObjectToWorldNormal(n);
                output.normalOS = n;
                return output;
            }

            half4 Frag(Varyings input) : SV_Target
            {
                float3 n = normalize(input.normalWS);
                float3 v = GetWorldSpaceNormalizeViewDir(input.positionWS);
                float3 tex = TriplanarFabric(input.positionOS, normalize(input.normalOS));

                float weave = tex.x;
                float fiber = tex.y;
                float fine = tex.z;

                half3 fabric = lerp(_FabricColor.rgb, _LightThreadColor.rgb, saturate((weave - 0.78) * 1.8));
                fabric *= lerp(1.0 - _WeaveStrength, 1.0 + _WeaveStrength, saturate(weave));
                fabric *= 1.0 + (fiber - 0.5) * _FiberStrength + fine * _FiberStrength * 0.45;

                // Broad painted folds: cartoon-style light and dark bands rather than realistic gloss.
                float foldPattern = sin((input.positionOS.x + input.positionOS.z * 0.6) * (_DeformFrequency * 1.25));
                float foldMask = smoothstep(0.15, 0.85, abs(foldPattern));
                fabric = lerp(fabric, _FoldColor.rgb, foldMask * _FoldStrength * 3.0);

                float4 shadowCoord = TransformWorldToShadowCoord(input.positionWS);
                Light mainLight = GetMainLight(shadowCoord);
                float ndl = dot(n, mainLight.direction);
                float wrapped = saturate(ndl * 0.5 + 0.5);
                float toon = floor(wrapped * _ToonSteps) / max(_ToonSteps - 1.0, 1.0);
                half3 toonLight = lerp(_ShadowColor.rgb, half3(1,1,1), saturate(toon));
                toonLight = lerp(half3(1,1,1), toonLight, _ShadowStrength);

                float shadowAtten = mainLight.distanceAttenuation * mainLight.shadowAttenuation;
                half3 lit = fabric * toonLight * (0.65 + mainLight.color * shadowAtten * 0.65);
                lit += SampleSH(n) * fabric * 0.25;

                float rim = pow(1.0 - saturate(dot(n, v)), 2.5) * _RimStrength;
                lit += _LightThreadColor.rgb * rim;

                return half4(saturate(lit), 1.0);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
