Shader "Recycle/Box"
{
    Properties
    {
        _CardColor("Cardboard color", Color) = (0.76, 0.58, 0.36, 1)
        _DarkColor("Cardboard dark", Color) = (0.58, 0.41, 0.24, 1)
        _TapeColor("Tape color", Color) = (0.82, 0.68, 0.45, 1)
        _TapeWidth("Tape width", Range(0.05, 0.4)) = 0.18
        _TapeDrop("Tape drop on sides", Range(0, 0.4)) = 0.15
        _LabelColor("Label color", Color) = (0.95, 0.95, 0.92, 1)
        _InkColor("Print ink", Color) = (0.15, 0.1, 0.08, 1)
        _FluteCount("Flute lines", Range(10, 120)) = 60
        _Smoothness("Smoothness", Range(0, 1)) = 0.08
        _Wrap("Light wrap", Range(0, 1)) = 0.3
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" "RenderPipeline"="UniversalPipeline" }

        HLSLINCLUDE
        #include "../RecycleCommon.hlsl"

        CBUFFER_START(UnityPerMaterial)
            half4 _CardColor;
            half4 _DarkColor;
            half4 _TapeColor;
            half4 _LabelColor;
            half4 _InkColor;
            float _TapeWidth;
            float _TapeDrop;
            float _FluteCount;
            float _Smoothness;
            float _Wrap;
        CBUFFER_END
        ENDHLSL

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
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH

            half4 Frag(Varyings i) : SV_Target
            {
                float faceId;
                float2 uv = FaceUV(i.positionOS, normalize(i.normalOS), faceId);
                half side = (faceId < 1.5 || faceId > 3.5) ? 1 : 0;
                half top = abs(faceId - 2.0) < 0.5 ? 1 : 0;

                float3 nWS = normalize(i.normalWS);
                float3 vWS = GetWorldSpaceNormalizeViewDir(i.positionWS);

                // cardboard paper with fibre grain and flutes
                half grain = FBM2(uv * float2(30.0, 6.0));
                half3 card = lerp(_CardColor.rgb, _DarkColor.rgb, grain * 0.6);
                half flute = sin(uv.y * _FluteCount * 6.2831853) * 0.5 + 0.5;
                card *= 1.0 - flute * 0.05 * side;
                half wear = 1.0 - smoothstep(0.0, 0.08, EdgeDist(uv));
                card = lerp(card, _DarkColor.rgb * 0.85, wear * 0.45);

                // packing tape: over the top, drops down the +Z / -Z faces
                half tapeTop = top * (1.0 - smoothstep(_TapeWidth * 0.5 - 0.005, _TapeWidth * 0.5 + 0.005, abs(uv.x - 0.5)));
                half tapeSide = (faceId > 3.5 ? 1 : 0)
                              * (1.0 - smoothstep(_TapeWidth * 0.5 - 0.005, _TapeWidth * 0.5 + 0.005, abs(uv.x - 0.5)))
                              * step(1.0 - _TapeDrop, uv.y);
                half tape = saturate(tapeTop + tapeSide);
                half tapeWrinkle = Noise2(uv * float2(40.0, 6.0)) * 0.12;

                // shipping label on +X face
                half isLabelFace = abs(faceId - 0.0) < 0.5 ? 1 : 0;
                float2 lq = (uv - float2(0.25, 0.30)) / float2(0.50, 0.40);
                half labelBox = isLabelFace * step(0.0, lq.x) * step(lq.x, 1.0) * step(0.0, lq.y) * step(lq.y, 1.0);
                half barcode = labelBox * step(lq.y, 0.38) * step(0.1, lq.y) * step(0.1, lq.x) * step(lq.x, 0.9)
                             * step(0.5, Hash21(float2(floor(lq.x * 42.0), 2.0)));
                float tr = floor(lq.y * 10.0);
                half textRow = labelBox * step(0.45, lq.y) * step(lq.y, 0.9) * step(0.2, frac(lq.y * 10.0)) * step(frac(lq.y * 10.0), 0.6)
                             * step(0.1, lq.x) * step(lq.x, lerp(0.4, 0.9, Hash21(float2(tr, 3.0))));
                half labelInk = saturate(barcode + textRow);

                // "this way up" arrow on -X face
                half isArrowFace = abs(faceId - 1.0) < 0.5 ? 1 : 0;
                half shaft = step(abs(uv.x - 0.5), 0.06) * step(0.25, uv.y) * step(uv.y, 0.55);
                half head = step(0.55, uv.y) * step(uv.y, 0.75) * step(abs(uv.x - 0.5), (0.75 - uv.y) * 0.9);
                half arrow = isArrowFace * saturate(shaft + head);

                half3 col = card;
                col = lerp(col, _InkColor.rgb, arrow * 0.85);
                col = lerp(col, _LabelColor.rgb, labelBox);
                col = lerp(col, _InkColor.rgb, labelInk);
                col = lerp(col, _TapeColor.rgb * (1.0 - tapeWrinkle), tape);

                half smoothV = lerp(_Smoothness, 0.6, tape);
                LightTerms L = EvalLight(i.positionWS, nWS, vWS, smoothV, _Wrap);
                col = col * L.diffuse + L.specular;
                return half4(col, 1);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Back

            HLSLPROGRAM
            #pragma vertex ShadowVert
            #pragma fragment ShadowFrag
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode"="DepthOnly" }
            ZWrite On
            ColorMask R
            Cull Back

            HLSLPROGRAM
            #pragma vertex DepthVert
            #pragma fragment DepthFrag
            ENDHLSL
        }
    }
}