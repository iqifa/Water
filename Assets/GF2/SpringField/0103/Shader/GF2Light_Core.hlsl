#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
// #include "GF2MaterialBuffer.hlsl"
#include"GLMaterialParam.hlsl"


float GFFacediffuse(GFVaryings input,float3 lightDirection,out float4 mask)
{
    
}


float3 GFArtisticLighting (GFVaryings input,float3 vertextNormal,float3 view,float3 baseColor,float3 faceShadow,Light light)
{
    float LightStren=saturate(dot(vertextNormal,light.direction));
    
    bool isFace=_GFRole==1||_GFRole==4;
    float mask=0;
    
    if (isFace)
    {
        float2 uv=_UseSpecularUV2>.5?input.uv2:input.uv;
        
        mask=SAMPLE_TEXTURE2D(_BlendTex,sampler_BlendTex,uv);
        float mirror=SAMPLE_TEXTURE2D(_BlendTex,sampler_BlendTex,float2(1-uv.x,uv.y)).r;


        float3 local=SafeNormalize(TransformWorldToObjectDir(lightDirection,false));
        if(_GFUseHeadBasis>0.5)
        {
            local=float3(dot(lightDirection,_GFHeadRightWS.xyz),0,dot(lightDirection,_GFHeadForwardWS.xyz));
        }
        float2 xz=local.xz/max(length(local.xz),1e-5);

        float phase=xz.y*0.5+(mask.a<0.5?0.5:1.5);
        float lo=mask.a<0.5?mirror:mask.r;
        float hi=mask.a<0.5?mask.r:mirror;
        if(xz.x<0) phase=2-phase;
        float width=max(_BlendSmoothness,0.0001);
        float a=frac((phase-width*0.5+4)*0.5)*2;
        float b=frac((phase+width*0.5+4)*0.5)*2;
        float u=saturate((lo-a)/width);
        float w=1-saturate((2-a-hi)/width);
        float first=a<1?u:w;
        float second=1-saturate((b-lo)/width);
        float threshold=b<1?min(second,first):max(w,first);
        float3 local=SafeNormalize(TransformWorldToObjectDir(lightDirection,false));
        return threshold*(1-abs(local.z)*0.5);
    }
    
    
    
    
}