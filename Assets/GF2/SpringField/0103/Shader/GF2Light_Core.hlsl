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
        float2 uv=_UseSpecularUV2>.5?input.uv:input.uv2;
        
        mask=SAMPLE_TEXTURE2D()
    }
    
    
    
    
}