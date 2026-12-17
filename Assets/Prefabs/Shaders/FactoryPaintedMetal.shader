Shader "RecycleRevival/Factory Metal Beam Toon"
{
    Properties
    {
        _BeamColor("Beam Main Colour", Color) = (0.34, 0.38, 0.42, 1)
        _FlangeColor("Flange / Rib Colour", Color) = (0.46, 0.51, 0.56, 1)
        _Edge("Edge Highlight", Color) = (0.72, 0.76, 0.80, 1)
        _Dark("Crevice / Joint Shadow", Color) = (0.14, 0.16, 0.20, 1)
        _Rust("Rust", Color) = (0.58, 0.29, 0.13, 1)
        _RibCount("Lengthwise Ribs", Range(1, 8)) = 3
        _JointCount("Cross Joints", Range(1, 10)) = 4
        _Wear("Rust / Edge Wear", Range(0, 1)) = 0.25
        _Bands("Cel Shading Bands", Range(2, 5)) = 3
    }

    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry" }
        Pass
        {
            Name "Forward"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct A
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                float2 uv         : TEXCOORD0;
            };

            struct V
            {
                float4 positionCS : SV_POSITION;
                float3 normalWS   : TEXCOORD0;
                float3 posWS      : TEXCOORD1;
                float2 uv         : TEXCOORD2;
            };

            CBUFFER_START(UnityPerMaterial)
                half4 _BeamColor;
                half4 _FlangeColor;
                half4 _Edge;
                half4 _Dark;
                half4 _Rust;
                float _RibCount;
                float _JointCount;
                float _Wear;
                float _Bands;
            CBUFFER_END

            float hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float noise2D(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float2 u = f * f * (3.0 - 2.0 * f);
                return lerp(
                    lerp(hash21(i), hash21(i + float2(1.0, 0.0)), u.x),
                    lerp(hash21(i + float2(0.0, 1.0)), hash21(i + float2(1.0, 1.0)), u.x),
                    u.y
                );
            }

            V vert(A i)
            {
                V o;
                VertexPositionInputs p = GetVertexPositionInputs(i.positionOS.xyz);
                o.positionCS = p.positionCS;
                o.normalWS = TransformObjectToWorldNormal(i.normalOS);
                o.posWS = p.positionWS;
                o.uv = i.uv;
                return o;
            }

            half4 frag(V i) : SV_Target
            {
                half3 N = normalize(i.normalWS);

                // Lengthwise structural ribs/flanges along U, cross-joints along V
                float ribCoord = abs(frac(i.uv.y * _RibCount) - 0.5) * 2.0;
                float ribMask = smoothstep(0.62, 0.78, ribCoord);
                float ribCrease = smoothstep(0.06, 0.0, abs(ribCoord - 0.62)) +
                                  smoothstep(0.06, 0.0, abs(ribCoord - 0.78));

                float jointCoord = abs(frac(i.uv.x * _JointCount) - 0.5) * 2.0;
                float jointSeam = smoothstep(0.05, 0.0, 1.0 - jointCoord);

                half3 c = lerp(_BeamColor.rgb, _FlangeColor.rgb, ribMask);
                c = lerp(c, _Dark.rgb, saturate(ribCrease * 0.65 + jointSeam * 0.80));

                // Crisp toon edge highlight along rib borders and UV edges
                float uvEdge = min(min(i.uv.x, 1.0 - i.uv.x), min(i.uv.y, 1.0 - i.uv.y));
                float edgeMask = saturate(ribCrease * 0.8 + (1.0 - smoothstep(0.0, 0.03, uvEdge)));
                c = lerp(c, _Edge.rgb, edgeMask * 0.65);

                // Stepped rust patches driven by world/UV noise
                float rustNoise = noise2D(i.posWS.xy * 2.5 + i.posWS.z * 2.5);
                float rustPatch = step(0.72 - _Wear * 0.35, rustNoise) * _Wear;
                c = lerp(c, _Rust.rgb, saturate(rustPatch));

                // Stepped cel lighting with shadow attenuation
                float4 shadowCoord = TransformWorldToShadowCoord(i.posWS);
                Light l = GetMainLight(shadowCoord);
                half ndl = saturate(dot(N, normalize(l.direction)) * 0.5 + 0.5);
                float bands = max(_Bands, 2.0);
                float toonBand = floor(ndl * bands) / (bands - 1.0);
                float litFactor = lerp(0.55, 1.0, toonBand) * l.shadowAttenuation;

                // Subtle cartoon rim highlight
                half3 V = normalize(GetWorldSpaceViewDir(i.posWS));
                float rim = step(0.72, 1.0 - saturate(dot(N, V))) * 0.22;

                c = c * litFactor * l.color.rgb + _Edge.rgb * rim;

                return half4(c, 1.0);
            }
            ENDHLSL
        }
    }
    FallBack Off
}