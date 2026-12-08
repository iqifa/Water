#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
// #include "GF2MaterialBuffer.hlsl"
#include"GLMaterialParam.hlsl"


float2 GFHeadXZ(float3 direction)
{
    float3 local = SafeNormalize(TransformWorldToObjectDir(direction, false));
    if (_GFUseHeadBasis > 0.5)
    {
        local = float3(dot(direction, _GFHeadRightWS.xyz), 0, dot(direction, _GFHeadForwardWS.xyz));
    }
    return local.xz / max(length(local.xz), 1e-5);
}

float GFFacediffuse(GFVaryings input, float3 lightDirection, out float4 mask)
{
}


float3 GFArtisticLighting(GFVaryings input, float3 vertextNormal, float3 view, float3 baseColor, float3 faceShadow,
                          Light light)
{
    float LightStren = saturate(dot(vertextNormal, light.direction));

    bool isFace = _GFRole == 1 || _GFRole == 4;
    float mask = 0;
    float3 diffuseColor = float3(0, 0, 0);
    if (isFace)
    {
        float2 uv = _UseSpecularUV2 > .5 ? input.uv2 : input.uv;

        mask = SAMPLE_TEXTURE2D(_BlendTex, sampler_BlendTex, uv);
        float mirror = SAMPLE_TEXTURE2D(_BlendTex, sampler_BlendTex, float2(1-uv.x,uv.y)).r;
        
        float2 xz = GFHeadXZ(light.direction);

        float phase = xz.y * 0.5 + (mask.a < 0.5 ? 0.5 : 1.5);
        float lo = mask.a < 0.5 ? mirror : mask.r;
        float hi = mask.a < 0.5 ? mask.r : mirror;
        if (xz.x < 0) phase = 2 - phase;
        float width = max(_BlendSmoothness, 0.0001);
        float a = frac((phase - width * 0.5 + 4) * 0.5) * 2;
        float b = frac((phase + width * 0.5 + 4) * 0.5) * 2;
        float u = saturate((lo - a) / width);
        float w = 1 - saturate((2 - a - hi) / width);
        float first = a < 1 ? u : w;
        float second = 1 - saturate((b - lo) / width);
        float threshold = b < 1 ? min(second, first) : max(w, first);
        local = SafeNormalize(TransformWorldToObjectDir(light.direction, false));
        LightStren = threshold * (1 - abs(local.z) * 0.5);
    }
    LightStren*=light.shadowAttenuation*(1-faceShadow);
    diffuseColor=SAMPLE_TEXTURE2D(_RampMapTex,sampler_RampMapTex,float2(LightStren,0.125));
    float3 spec=0;
    
    
    float2 uv=_UseSpecularUV2>0.5?input.uv2:input.uv;
    
    
    uv.y-=view.y*_AnisotropyShift;
    if (!isFace)
    {
        float3 painted=SAMPLE_TEXTURE2D(_BlendTex,sampler_BlendTex,uv).rgb;
        spec=painted*saturate(dot(vertextNormal,view))*_Anisotrop*(.1*1/PI+.9*1/PI+LightStren);
    }
    else
    {
        float2 mixed=normalize(lerp( GFHeadXZ(light.direction),GFHeadXZ(view),0.85)+float2(1e-7,0));
        if (mixed.x<0)
            uv.x=1-uv.x;
        
        
        float4 specMask=SAMPLE_TEXTURE2D(_BlendTex,sampler_BlendTex,uv);
        float threshold=clamp(saturate(-mixed.y-cos(PI/4))/(1-cos(PI/4)),0.01,0.99);
        float area=step(threshold,specMask.b)*step(1-threshold,specMask.g);
        
        float power=area*saturate(dot(vertextNormal,view))*_Anisotropy*0.318310*saturate(mask.g*4-3);
        spec=(power*LightStren*(0.1+0.9*light.shadowAttenuation)).xxx;
    }
    
}
