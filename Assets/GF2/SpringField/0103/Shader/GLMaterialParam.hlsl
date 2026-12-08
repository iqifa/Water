#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

struct GFAttributes
{
    float4 positionOS:POSITION;
    float3 normalOS:NORMAL;
    float4 tangentOS:TANGENT;
    float2 uv:TEXCOORD0;
    float2 uv2:TEXCOORD1;
    float4 color:COLOR;
    UNITY_VERTEX_INPUT_INSTANCE_ID
};

struct GFVaryings
{
    float4 positionCS:SV_POSITION;
    float2 uv:TEXCOORD0;
    float3 positionWS:TEXCOORD1;
    float3 normalWS:TEXCOORD2;
    float4 tangentWS:TEXCOORD3;
    float4 shadowCoord:TEXCOORD4;
    float fog:TEXCOORD5;
    float eyeShift:TEXCOORD6;
    float2 uv2:TEXCOORD7;
    UNITY_VERTEX_INPUT_INSTANCE_ID
    UNITY_VERTEX_OUTPUT_STEREO
};

struct GFOut
{
    float4 rt0_HDRColor:SV_Target0;
    float4 rt1_NormalFlag:SV_Target1;
};


TEXTURE2D(_AlbedoTex);
SAMPLER(sampler_AlbedoTex);
TEXTURE2D(_BumpMap);
SAMPLER(sampler_BumpMap);
TEXTURE2D(_RMOTex);
SAMPLER(sampler_RMOTex);
TEXTURE2D(_RampMapTex);
SAMPLER(sampler_RampMapTex);
TEXTURE2D(_BlendTex);
SAMPLER(sampler_BlendTex);

CBUFFER_START(UnityPerMaterial)
    float _front;
    float _UseRamp;
    half _BloomWeightParam;
    float _Test;
    float _AnisotropicSpecular;
    float _UseGIFlatten;
    float _EmissiveIntensity;
    float4 _FinalTint;
    float _GFRole;
    float _UseSpecularUV2;
    float _GFUseHeadBasis;
CBUFFER_END
