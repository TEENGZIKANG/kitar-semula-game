#ifndef RECYCLE_COMMON_INCLUDED
#define RECYCLE_COMMON_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

// ---------------------------------------------------------------
// Structs + vertex
// ---------------------------------------------------------------
struct Attributes
{
    float4 positionOS : POSITION;
    float3 normalOS   : NORMAL;
};

struct Varyings
{
    float4 positionCS : SV_POSITION;
    float3 positionWS : TEXCOORD0;
    float3 normalWS   : TEXCOORD1;
    float3 positionOS : TEXCOORD2;
    float3 normalOS   : TEXCOORD3;
};

Varyings Vert(Attributes IN)
{
    Varyings o;
    VertexPositionInputs vp = GetVertexPositionInputs(IN.positionOS.xyz);
    o.positionCS = vp.positionCS;
    o.positionWS = vp.positionWS;
    o.normalWS   = TransformObjectToWorldNormal(IN.normalOS);
    o.positionOS = IN.positionOS.xyz;
    o.normalOS   = IN.normalOS;
    return o;
}

// ---------------------------------------------------------------
// Cube face mapping (does not depend on mesh UVs).
// Assumes the default Unity cube (object space -0.5 .. 0.5).
// faceId: 0=+X 1=-X 2=+Y(top) 3=-Y(bottom) 4=+Z 5=-Z
// ---------------------------------------------------------------
float2 FaceUV(float3 p, float3 n, out float faceId)
{
    float3 a = abs(n);
    float2 uv;
    if (a.x > a.y && a.x > a.z)
    {
        uv = float2(-p.z * sign(n.x), p.y);
        faceId = n.x > 0 ? 0 : 1;
    }
    else if (a.y > a.z)
    {
        uv = float2(p.x, -p.z * sign(n.y));
        faceId = n.y > 0 ? 2 : 3;
    }
    else
    {
        uv = float2(p.x * sign(n.z), p.y);
        faceId = n.z > 0 ? 4 : 5;
    }
    return saturate(uv + 0.5);
}

float EdgeDist(float2 uv)
{
    float2 d = min(uv, 1.0 - uv);
    return min(d.x, d.y);
}

float SdRoundBox(float2 p, float2 b, float r)
{
    float2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// ---------------------------------------------------------------
// Noise
// ---------------------------------------------------------------
float Hash21(float2 p)
{
    p = frac(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return frac(p.x * p.y);
}

float Hash31(float3 p)
{
    p = frac(p * float3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return frac((p.x + p.y) * p.z);
}

float Noise2(float2 p)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = Hash21(i);
    float b = Hash21(i + float2(1, 0));
    float c = Hash21(i + float2(0, 1));
    float d = Hash21(i + float2(1, 1));
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float Noise3(float3 p)
{
    float3 i = floor(p);
    float3 f = frac(p);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = Hash31(i);
    float n100 = Hash31(i + float3(1, 0, 0));
    float n010 = Hash31(i + float3(0, 1, 0));
    float n110 = Hash31(i + float3(1, 1, 0));
    float n001 = Hash31(i + float3(0, 0, 1));
    float n101 = Hash31(i + float3(1, 0, 1));
    float n011 = Hash31(i + float3(0, 1, 1));
    float n111 = Hash31(i + float3(1, 1, 1));
    return lerp(lerp(lerp(n000, n100, f.x), lerp(n010, n110, f.x), f.y),
                lerp(lerp(n001, n101, f.x), lerp(n011, n111, f.x), f.y), f.z);
}

float FBM2(float2 p)
{
    float v = 0.0;
    float a = 0.5;
    for (int k = 0; k < 3; k++)
    {
        v += a * Noise2(p);
        p *= 2.03;
        a *= 0.5;
    }
    return v;
}

float FBM3(float3 p)
{
    return Noise3(p) * 0.65 + Noise3(p * 2.1) * 0.35;
}

// Bends the normal using 3D noise (used for wrinkles)
float3 PerturbNormalOS(float3 pOS, float3 nOS, float freq, float strength)
{
    float e = 0.05;
    float3 p = pOS * freq;
    float h = FBM3(p);
    float3 g = float3(FBM3(p + float3(e, 0, 0)) - h,
                      FBM3(p + float3(0, e, 0)) - h,
                      FBM3(p + float3(0, 0, e)) - h) / e;
    g -= dot(g, nOS) * nOS;
    return normalize(nOS - g * strength);
}

// ---------------------------------------------------------------
// Lighting (main light + SH ambient, wrapped diffuse, blinn spec)
// ---------------------------------------------------------------
struct LightTerms
{
    half3 diffuse;
    half3 specular;
};

LightTerms EvalLight(float3 posWS, float3 nWS, float3 vWS, half smoothness, half wrap)
{
    Light mainLight = GetMainLight(TransformWorldToShadowCoord(posWS));
    half atten = mainLight.distanceAttenuation * mainLight.shadowAttenuation;
    half ndl = saturate((dot(nWS, mainLight.direction) + wrap) / (1.0 + wrap));
    float3 h = normalize(mainLight.direction + vWS);
    half nh = saturate(dot(nWS, h));
    half power = exp2(10.0 * smoothness + 1.0);
    half spec = pow(nh, power) * smoothness * 2.0 * ndl;

    LightTerms t;
    t.diffuse = mainLight.color * (ndl * atten) + SampleSH(nWS);
    t.specular = mainLight.color * (spec * atten);
    return t;
}

// Cheap fake studio environment for reflections
half3 FakeEnv(float3 r, half3 sky, half3 horizon, half3 ground)
{
    half up = saturate(r.y);
    half down = saturate(-r.y);
    half3 c = lerp(horizon, sky, pow(up, 0.6));
    return lerp(c, ground, pow(down, 0.6));
}

half SoftBox(float3 r, float3 dir, half size)
{
    return smoothstep(1.0 - size, 1.0 - size * 0.4, dot(normalize(r), dir));
}

// ---------------------------------------------------------------
// Shadow caster + depth only
// ---------------------------------------------------------------
float3 _LightDirection;
float3 _LightPosition;

struct ShadowVaryings
{
    float4 positionCS : SV_POSITION;
};

ShadowVaryings ShadowVert(Attributes IN)
{
    ShadowVaryings o;
    float3 pWS = TransformObjectToWorld(IN.positionOS.xyz);
    float3 nWS = TransformObjectToWorldNormal(IN.normalOS);
#if _CASTING_PUNCTUAL_LIGHT_SHADOW
    float3 lightDir = normalize(_LightPosition - pWS);
#else
    float3 lightDir = _LightDirection;
#endif
    float4 cs = TransformWorldToHClip(ApplyShadowBias(pWS, nWS, lightDir));
#if UNITY_REVERSED_Z
    cs.z = min(cs.z, UNITY_NEAR_CLIP_VALUE * cs.w);
#else
    cs.z = max(cs.z, UNITY_NEAR_CLIP_VALUE * cs.w);
#endif
    o.positionCS = cs;
    return o;
}

half4 ShadowFrag(ShadowVaryings i) : SV_Target
{
    return 0;
}

float4 DepthVert(Attributes IN) : SV_POSITION
{
    return TransformObjectToHClip(IN.positionOS.xyz);
}

half4 DepthFrag(float4 p : SV_POSITION) : SV_Target
{
    return 0;
}

#endif
