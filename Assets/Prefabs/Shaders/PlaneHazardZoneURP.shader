Shader "Custom/PlaneHazardZoneURP"
{
    Properties
    {
        [MainColor] _BaseColor("Floor Tint", Color) = (0.12, 0.13, 0.13, 1)
        _HazardColor("Hazard Yellow", Color) = (1.0, 0.72, 0.05, 1)
        _StripeDark("Stripe Dark", Color) = (0.12, 0.12, 0.10, 1)
        _InnerLineColor("Inner Safety Line", Color) = (1.0, 0.78, 0.18, 1)

        [Header(Zone Dimensions)]
        _UseManualSize("Use Manual Width/Length", Range(0, 1)) = 0
        _ZoneWidth("Zone Width (X)", Float) = 4.0
        _ZoneLength("Zone Length (Z)", Float) = 4.0

        [Header(Hazard Border)]
        _BorderWidth("Hazard Border Width", Range(0.02, 1.5)) = 0.35
        _StripeDensity("Stripe Density", Range(1, 20)) = 5.0
        _StripeAngle("Stripe Angle", Range(-3.14, 3.14)) = 0.785
        _StripeThickness("Yellow Stripe Thickness", Range(0.1, 0.9)) = 0.58

        [Header(Inner Dashed Line)]
        _InnerMargin("Inner Line Margin", Range(0.05, 2.0)) = 0.55
        _LineWidth("Inner Line Width", Range(0.005, 0.15)) = 0.025
        _DashCount("Dash Count", Range(2, 60)) = 16
        _DashGap("Dash Gap", Range(0.05, 0.8)) = 0.35

        [Header(Appearance)]
        _Opacity("Marking Opacity", Range(0, 1)) = 0.92
        _UseWorldScale("Use World Scale Stripes", Range(0, 1)) = 1
        _WorldStripeScale("World Stripe Scale", Range(0.5, 20)) = 5.0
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
            Name "UniversalForward"
            Tags { "LightMode" = "UniversalForward" }

            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Off

            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
            };

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor;
                half4 _HazardColor;
                half4 _StripeDark;
                half4 _InnerLineColor;

                float _UseManualSize;
                float _ZoneWidth;
                float _ZoneLength;

                float _BorderWidth;
                float _StripeDensity;
                float _StripeAngle;
                float _StripeThickness;

                float _InnerMargin;
                float _LineWidth;
                float _DashCount;
                float _DashGap;

                float _Opacity;
                float _UseWorldScale;
                float _WorldStripeScale;
            CBUFFER_END

            Varyings Vert(Attributes input)
            {
                Varyings o;
                VertexPositionInputs p = GetVertexPositionInputs(input.positionOS.xyz);
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.uv = input.uv;
                return o;
            }

            // Distance from any point in [0..width, 0..length] to the nearest outer edge
            float2 RectLocalPos(float2 uv, float width, float length)
            {
                return float2(uv.x * width, uv.y * length);
            }

            float RectEdgeDistance(float2 pos, float width, float length)
            {
                return min(min(pos.x, width - pos.x), min(pos.y, length - pos.y));
            }

            half4 Frag(Varyings i) : SV_Target
            {
                float2 uv = saturate(i.uv);

                // Estimate world dimensions of the quad/plane from screen-space derivatives
                // when manual size is off, or use explicit _ZoneWidth / _ZoneLength.
                float2 dpdx = abs(ddx(i.positionWS.xz));
                float2 dpdy = abs(ddy(i.positionWS.xz));
                float2 duvdx = max(abs(ddx(uv)), 1e-5);
                float2 duvdy = max(abs(ddy(uv)), 1e-5);

                float estWidth  = max((dpdx.x / duvdx.x + dpdy.x / duvdy.x) * 0.5, 0.01);
                float estLength = max((dpdx.y / duvdx.y + dpdy.y / duvdy.y) * 0.5, 0.01);

                float width  = lerp(estWidth,  max(_ZoneWidth, 0.01),  saturate(_UseManualSize));
                float length = lerp(estLength, max(_ZoneLength, 0.01), saturate(_UseManualSize));

                float2 pos = RectLocalPos(uv, width, length);
                float edge = RectEdgeDistance(pos, width, length);

                // Diagonal alternating yellow/dark stripes in real units so width & length
                // changes never stretch or squash the stripes.
                float2 dir = float2(cos(_StripeAngle), sin(_StripeAngle));
                float uvPhase = dot(pos, dir) * _StripeDensity;
                float worldPhase = dot(i.positionWS.xz, dir) * _WorldStripeScale;
                float stripePhase = lerp(uvPhase, worldPhase, saturate(_UseWorldScale));

                float stripeCell = frac(stripePhase);
                float yellowMask = step(1.0 - _StripeThickness, stripeCell);

                float aa = max(fwidth(edge), 0.002);
                float borderMask = 1.0 - smoothstep(_BorderWidth - aa, _BorderWidth + aa, edge);
                half3 stripeColor = lerp(_StripeDark.rgb, _HazardColor.rgb, yellowMask);

                // Dashed rectangular inner clearance line in real units.
                float m = clamp(_InnerMargin, 0.0, min(width, length) * 0.45);
                float minX = m;
                float maxX = max(width - m, minX + 0.001);
                float minY = m;
                float maxY = max(length - m, minY + 0.001);

                float dLeft   = abs(pos.x - minX);
                float dRight  = abs(pos.x - maxX);
                float dBottom = abs(pos.y - minY);
                float dTop    = abs(pos.y - maxY);

                float verticalDist   = min(dLeft, dRight);
                float horizontalDist = min(dBottom, dTop);

                float spanY = max(maxY - minY, 0.001);
                float spanX = max(maxX - minX, 0.001);

                float verticalAlong   = saturate((pos.y - minY) / spanY);
                float horizontalAlong = saturate((pos.x - minX) / spanX);

                float vDash = step(_DashGap, frac(verticalAlong * _DashCount));
                float hDash = step(_DashGap, frac(horizontalAlong * _DashCount));

                float lineAA = max(fwidth(pos.x + pos.y) * 0.5, 0.002);
                float verticalLine   = (1.0 - smoothstep(_LineWidth, _LineWidth + lineAA, verticalDist)) * vDash;
                float horizontalLine = (1.0 - smoothstep(_LineWidth, _LineWidth + lineAA, horizontalDist)) * hDash;

                // Restrict each side to its own span to avoid extending dashes into corners.
                verticalLine   *= step(minY, pos.y) * step(pos.y, maxY);
                horizontalLine *= step(minX, pos.x) * step(pos.x, maxX);

                float innerMask = saturate(max(verticalLine, horizontalLine));

                half3 color = _BaseColor.rgb;
                color = lerp(color, stripeColor, borderMask);
                color = lerp(color, _InnerLineColor.rgb, innerMask);

                float alpha = saturate(max(borderMask, innerMask) * _Opacity);
                return half4(color, alpha);
            }
            ENDHLSL
        }
    }
}