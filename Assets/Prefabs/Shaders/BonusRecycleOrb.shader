
Shader "Recycle/BonusEventOrb"
{
    Properties
    {
        [Header(Main Appearance)]
        _BaseColor ("Base Color", Color) = (0.45, 0.75, 1, 0.25)
        _GlowColor ("Glow Color", Color) = (1, 0.55, 0.9, 1)
        _SecondaryColor ("Secondary Color", Color) = (0.25, 0.9, 1, 1)

        [Header(Fresnel Glow)]
        _RimPower ("Rim Power", Range(0.5, 8)) = 2.5
        _RimIntensity ("Rim Intensity", Range(0, 5)) = 2.5

        [Header(Animation)]
        _PulseSpeed ("Pulse Speed", Range(0, 8)) = 2
        _PulseAmount ("Pulse Amount", Range(0, 0.5)) = 0.12
        _BandSpeed ("Energy Speed", Range(0, 5)) = 1.5
        _BandFrequency ("Energy Frequency", Range(1, 30)) = 12

        [Header(Glow)]
        _EmissionStrength ("Emission Strength", Range(0, 8)) = 2
        _Transparency ("Transparency", Range(0.05, 1)) = 0.32
        _BandIntensity ("Band Intensity", Range(0, 5)) = 1.5
    }

    SubShader
    {
        Tags
        {
            "RenderPipeline" = "UniversalPipeline"
            "RenderType" = "Transparent"
            "Queue" = "Transparent"
        }

        Pass
        {
            Name "BonusOrb"

            Tags { "LightMode" = "UniversalForward" }

            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Back

            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;
                float4 _GlowColor;
                float4 _SecondaryColor;

                float _RimPower;
                float _RimIntensity;

                float _PulseSpeed;
                float _PulseAmount;
                float _BandSpeed;
                float _BandFrequency;

                float _EmissionStrength;
                float _Transparency;
                float _BandIntensity;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS : TEXCOORD1;
                float3 viewDirWS : TEXCOORD2;
                float2 uv : TEXCOORD3;
            };

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                VertexPositionInputs pos =
                    GetVertexPositionInputs(IN.positionOS.xyz);

                OUT.positionHCS = pos.positionCS;
                OUT.positionWS = pos.positionWS;

                OUT.normalWS =
                    TransformObjectToWorldNormal(IN.normalOS);

                OUT.viewDirWS =
                    GetWorldSpaceViewDir(pos.positionWS);

                OUT.uv = IN.uv;

                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 normal = normalize(IN.normalWS);
                float3 viewDir = normalize(IN.viewDirWS);

                float time = _Time.y;

                // Pulsating animation
                float pulse =
                    1.0 + sin(time * _PulseSpeed) * _PulseAmount;

                // Fresnel effect
                float fresnel = pow(
                    1.0 - saturate(dot(normal, viewDir)),
                    _RimPower
                );

                // Animated energy bands
                float bandWave = sin(
                    (IN.uv.y * _BandFrequency
                    + time * _BandSpeed) * 6.28318
                );

                float bands = pow(
                    saturate(bandWave * 0.5 + 0.5),
                    5.0
                );

                // Animated colour blending
                float colourWave =
                    sin(time * 0.8 + IN.uv.y * 5.0) * 0.5 + 0.5;

                float3 energyColor = lerp(
                    _GlowColor.rgb,
                    _SecondaryColor.rgb,
                    colourWave
                );

                // Surface colour
                float3 baseColor = lerp(
                    _BaseColor.rgb,
                    energyColor,
                    fresnel * 0.65
                );

                // Glowing edges and energy bands
                float3 emission =
                    energyColor *
                    (fresnel * _RimIntensity
                    + bands * _BandIntensity * 0.35)
                    * _EmissionStrength * pulse;

                float3 finalColor = baseColor + emission;

                // Transparent centre, stronger glowing edges
                float alpha = saturate(
                    _Transparency + fresnel * 0.45
                    + bands * 0.08
                );

                alpha *= pulse * 0.9 + 0.1;

                return half4(finalColor, saturate(alpha));
            }

            ENDHLSL
        }
    }
}
