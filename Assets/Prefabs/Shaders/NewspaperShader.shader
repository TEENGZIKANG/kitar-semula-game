Shader "Recycle/Newspaper"
{
    Properties
    {
        _PaperColor("Paper color", Color) = (0.86, 0.83, 0.74, 1)
        _YellowColor("Aged paper color", Color) = (0.78, 0.68, 0.45, 1)
        _InkColor("Ink color", Color) = (0.12, 0.12, 0.13, 1)
        _Yellowing("Yellowing", Range(0, 1)) = 0.5
        _Columns("Text columns", Range(2, 5)) = 3
        _TextDensity("Text line density", Range(20, 80)) = 48
        _SheetCount("Stack sheet count (sides)", Range(5, 60)) = 28
        _Smoothness("Smoothness", Range(0, 1)) = 0.08
        _Wrap("Light wrap", Range(0, 1)) = 0.5
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" "RenderPipeline"="UniversalPipeline" }

        HLSLINCLUDE
        #include "../RecycleCommon.hlsl"

        CBUFFER_START(UnityPerMaterial)
            half4 _PaperColor;
            half4 _YellowColor;
            half4 _InkColor;
            float _Yellowing;
            float _Columns;
            float _TextDensity;
            float _SheetCount;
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
                half sideFace = (faceId < 1.5 || faceId > 3.5) ? 1 : 0;

                float3 nWS = normalize(i.normalWS);
                float3 vWS = GetWorldSpaceNormalizeViewDir(i.positionWS);

                half edge = EdgeDist(uv);
                half yellow = (1.0 - smoothstep(0.0, 0.15, edge)) * _Yellowing
                            + FBM2(uv * 4.0) * 0.15 * _Yellowing;
                half3 paper = lerp(_PaperColor.rgb, _YellowColor.rgb, saturate(yellow));
                half grain = Noise2(uv * 220.0) * 0.06;

                half3 col;

                if (sideFace > 0.5)
                {
                    // edge of a stack of folded sheets
                    float row = floor(uv.y * _SheetCount);
                    float f = frac(uv.y * _SheetCount);
                    half shade = 0.88 + Hash21(float2(row, faceId)) * 0.12;
                    half gap = smoothstep(0.0, 0.2, f) * (1.0 - smoothstep(0.8, 1.0, f));
                    col = paper * shade * lerp(0.7, 1.0, gap);
                }
                else
                {
                    // front page
                    half ink = 0;

                    // masthead
                    half mast = step(0.86, uv.y) * step(uv.y, 0.94) * step(0.08, uv.x) * step(uv.x, 0.92);
                    half mastInk = mast * lerp(0.2, 1.0, step(0.38, Hash21(float2(floor(uv.x * 40.0), 1.0))));

                    // headline (two rows)
                    float hv = (uv.y - 0.72) / 0.12;
                    half head = step(0.0, hv) * step(hv, 1.0);
                    float hr = floor(hv * 2.0);
                    float hf = frac(hv * 2.0);
                    half hlen = lerp(0.55, 0.92, Hash21(float2(hr, 7.0)));
                    half headInk = head * step(0.1, hf) * step(hf, 0.9) * step(0.08, uv.x) * step(uv.x, hlen);

                    // photo
                    float2 pq = (uv - float2(0.08, 0.40)) / float2(0.40, 0.26);
                    half photo = step(0.0, pq.x) * step(pq.x, 1.0) * step(0.0, pq.y) * step(pq.y, 1.0);
                    half pv = FBM2(pq * 4.0 + 3.0) * 0.7 + (1.0 - pq.y) * 0.3;
                    half photoInk = photo * lerp(0.15, 0.85, pv);
                    half photoBox = step(0.06, uv.x) * step(uv.x, 0.50) * step(0.38, uv.y) * step(uv.y, 0.68);

                    // text columns
                    float colCount = floor(_Columns + 0.5);
                    float cu = (uv.x - 0.08) / 0.84 * colCount;
                    float ci = floor(cu);
                    float cf = frac(cu);
                    half inCol = step(0.0, cu) * step(cu, colCount) * step(0.06, uv.y) * step(uv.y, 0.70);
                    half gutter = step(0.08, cf) * step(cf, 0.92);
                    float ri = floor(uv.y * _TextDensity);
                    float rf = frac(uv.y * _TextDensity);
                    half textLine = step(0.2, rf) * step(rf, 0.7);
                    half len = lerp(0.4, 1.0, Hash21(float2(ri, ci)));
                    half lenMask = step((cf - 0.08) / 0.84, len);
                    half skip = step(0.1, Hash21(float2(ri * 1.7, ci + 5.0)));
                    half textInk = inCol * gutter * textLine * lenMask * skip * 0.6 * (1.0 - photoBox);

                    ink = max(max(mastInk * 0.95, headInk * 0.9), max(textInk, photoInk));
                    col = lerp(paper, _InkColor.rgb, saturate(ink));

                    // fold crease
                    half fold = 1.0 - smoothstep(0.0, 0.012, abs(uv.y - 0.5));
                    col *= 1.0 - fold * 0.12;
                }

                col *= 1.0 + (grain - 0.03);

                LightTerms L = EvalLight(i.positionWS, nWS, vWS, _Smoothness, _Wrap);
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