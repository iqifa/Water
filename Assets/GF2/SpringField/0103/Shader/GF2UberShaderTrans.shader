Shader "GF2/GF2UberShaderTrans"
{
    Properties
    {
        _AlbedoTex("_Albedo",2D)="white"{}
        _BumpMap("_BumpMap",2D)="white"{}
        [Toggle]_front("front",Float)=0
        [Toggle]_UseRamp("_UseRamp",Float)=0
        _BloomWeightParam("_BloomWeightParam",Float)=0
        _RMOTex("_RMOTex",2D)="white"{}
        _RampMapTex("_RampMapTex",2D)="white"{}



        [Toggle]_Test("_Test",Float)=0
        [Toogle]_AnisotropicSpecular("_AnisotropicSpecular",Float)=0


        _GFTransparentMRT("_GFTransparentMRT",Float)=0
        _PreMulAlpha("_PreMulAlpha",Float)=0
        _UseGIFlatten("_UseGIFlatten",Float)=0
        _EmissiveIntensity("_EmissiveIntensity",Float)=0
        _FinalTint("_FinalTint",Color)="white"{}
        _GFFrameStateColor("_GFFrameStateColor",Color)="white"{}
        _GFFrameStateEnable("_GFFrameStateEnable",Float)=0

    }
    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
        }

        Pass
        {
            Name "GF_Forward_Lit_MRT"
            Tags
            {
                "LightMode" = "UniversalForward"
            }


            Cull Back
            ZWrite On
            ZTest LEqual


            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment transparentFrag


            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT


            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "GF2Light_Core.hlsl"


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
                #ifdef GF_TRANSPARENT
                float frameStateWeight TEXCOORD8;
                #endif

                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };


            TEXTURE2D(_AlbedoTex);
            SAMPLER(sampler_AlbedoTex);
            TEXTURE2D(_BumpMap);
            SAMPLER(sampler_BumpMap);
            TEXTURE2D(_RMOTex);
            SAMPLER(sampler_RMOTex);
            TEXTURE2D(_RampMapTex);
            SAMPLER(sampler_RampMapTex);

            CBUFFER_START(UnityPerMaterial)
                float _front;
                float _UseRamp;
                half _BloomWeightParam;
                float _Test;
                float _AnisotropicSpecular;

                float _GFTransparentMRT;
                float _PreMulAlpha;
                float _UseGIFlatten;
                float _EmissiveIntensity;

                float4 _FinalTint;
                float4 _GFFrameStateColor;
                float _GFFrameStateEnable;
            CBUFFER_END


            GFVaryings vert(GFAttributes input)
            {
                GFVaryings output;
                output.positionWS = TransformObjectToWorld(input.positionOS);
                output.positionCS = TransformObjectToHClip(input.positionOS);
                output.normalWS = TransformObjectToWorldDir(input.normalOS);
                output.tangentWS = float4(
                    TransformObjectToWorldDir(input.tangentOS.xyz),
                    input.tangentOS.w * GetOddNegativeScale()
                );
                output.uv = input.uv;
                output.uv2 = input.uv2;
                output.shadowCoord = TransformWorldToShadowCoord(TransformObjectToWorld(input.positionOS));
                output.fog = ComputeFogFactor(output.positionCS.z);


                #ifdef GF_TRANPARENT
                output.frameStateWeight = (1 - _GFFrameStateEnable < .01)？1 - ((sin(_Time.y * 5) + 1) * .35 + .2):0;
                #endif

                return output;
            }

            float PBR_D(float nh, float roughness)
            {
                roughness *= roughness;
                float denom = max((nh * roughness) * (nh * roughness) + 1 - nh * nh, 1e-8);
                float D = min(2048, (roughness / denom) * (roughness / denom));
                return D;
            }

            float PBR_V(float nv, float nl, float roughness)
            {
                roughness *= roughness;
                float V = min(1, 0.5 / max(
                                  nl * (nv * (1 - roughness) + roughness) + nv * (nl * (1 - roughness) +
                                      roughness), 0.0001));
                return V;
            }

            float2 EncodeOctahedronNormal(float3 n)
            {
                n = normalize(n);
                // L1 归一化投影到八面体
                n /= (abs(n.x) + abs(n.y) + abs(n.z));
                // 负半球折叠
                if (n.z < 0.0)
                {
                    float2 signNotZero = float2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
                    n.xy = (1.0 - abs(n.yx)) * signNotZero;
                }
                // 映射至 [0, 1] 写入 RGBA8
                return n.xy * 0.5 + 0.5;
            }


            float4 transparentFrag(GFVaryings input,FRONT_FACE_TYPE face: FRONT_FACE_SEMANTIC):SV_Target0
            {
                UNITY_SETUP_INSTANCE_ID(input);


                clip(0.5 - _GFTransparentMRT);


                float4 baseColor = SAMPLE_TEXTURE2D(_AlbedoTex, sampler_AlbedoTex, input.uv);
                float4 rmo = SAMPLE_TEXTURE2D(_RMOTex, sampler_RMOTex, input.uv);
                float4 packedNormal = SAMPLE_TEXTURE2D(_BumpMap, sampler_BumpMap, input.uv);
                float2 xy = float2(packedNormal.r * packedNormal.a, 1 - packedNormal.g) * 2 - 1;


                float3 geom = input.normalWS * (_front ? 1 : -1);

                float3 t = normalize(input.tangentWS.xyz);
                float3 b = cross(normalize(input.normalWS), t) * input.tangentWS.w;


                float3 normal = normalize(t * xy.x + b * xy.y + geom * sqrt(1 - min(dot(xy, xy), 1)));
                float3 view = SafeNormalize(GetWorldSpaceViewDir(input.positionWS));

                float roughness = rmo.r;
                float3 diffuse = baseColor.rgb * (1 - rmo.g), f0 = lerp(float3(0.04, 0.04, 0.04), baseColor.rgb, rmo.g);

                float k = mad(_PreMulAlpha, baseColor.a - 1, 1);


                float4 shadowCoor = TransformWorldToShadowCoord(input.positionWS);
                Light mainLight = GetMainLight(shadowCoor, input.positionWS, half4(1, 1, 1, 1));

                float3 h = normalize(view + mainLight.direction);
                float nl = max(dot(normal, mainLight.direction), 0), nh = max(dot(normal, h), 0), vh = max(
                                                                                  dot(view, h), 0);
                float nv = min(max(dot(normal, view), 0) + .00001, 1);

                float D = PBR_D(nh, roughness);
                float V = PBR_V(nv, nl, roughness);

                float fresnel = 1 + (saturate(f0.g * 50) - 1) * pow(max(1 - vh, .001), 5);

                float3 spec = (D * V * fresnel).xxx;
                if (_UseRamp > 0)
                {
                    float peakd = PBR_D(nh, roughness);
                    float peakv = PBR_V(vh, max(dot(mainLight.direction, h), 0), roughness);
                    float u = saturate((D * V / peakd) / peakv);
                    spec = SAMPLE_TEXTURE2D_LOD(_RampMapTex, sampler_RampMapTex, float2(u,0.375), 0).rgb;
                }
                float3 res;
                {
                    if (_UseRamp <= 0)
                        res = nl * shadowCoor.xxx;
                    float u = max(nl * shadowCoor * .999, .000061);
                    float3 c = SAMPLE_TEXTURE2D_LOD(_RampMapTex, sampler_RampMapTex, float2(u,true?.125:.875), 0).rgb;
                    res = c;
                }

                float3 diffuseColorMainLight = (diffuse * k + f0 * min(max(spec, 0), 10)) * res;


                float3 diffuseColorIndirect;
                {
                    float4 p = float4(normal, 1), q = normal.yzzx * normal.xyzz;
                    float3 sh = float3(dot(unity_SHAr, p), dot(unity_SHAg, p), dot(unity_SHAb, p))
                        + float3(dot(unity_SHBr, q), dot(unity_SHBg, q), dot(unity_SHBb, q)) + unity_SHC.rgb * (normal.x
                            * normal.x - normal.y * normal.y);
                    if (_UseGIFlatten <= 0)
                        diffuseColorIndirect = max(0, sh);
                    else
                    {
                        float3 positive = max(sh, .001);

                        float3 constantPart = float3(unity_SHAr.w, unity_SHAg.w, unity_SHAb.w)
                            + float3(unity_SHBr.z, unity_SHBg.z, unity_SHBb.z) * .3333;
                        const float3 luma = float3(.212673, .715152, .072175);
                        diffuseColorIndirect = positive / dot(positive, luma) * dot(constantPart, luma);
                    }
                }


                #if defined(_ADDITIONAL_LIGHTS)

                float3 lightPos = input.positionWS + geom * 0.005;
                uint count = GetAdditionalLightsCount();
                for (uint j = 0; j < count; j++)
                {
                    Light extra = GetAdditionalLight(j, lightPos, half4(1, 1, 1, 1));
                    // diffuseColorIndirect+= pbr light color
                }

                #endif


                float4 c = roughness * float4(-1, -.0275, -.572, .022) + float4(1, .0425, 1.04, -.04);
                float a = min(c.x * c.x, exp2(-9.28 * nv)) * c.x + c.y;
                float2 ab = a * float2(1.04, -1.04) + c.wz;

                if (_UseRamp > 0)
                {
                    float viewX = mul((float3x3)UNITY_MATRIX_V, mainLight.direction).x;
                    float3 direction = normalize(
                        sign(viewX) * float3(UNITY_MATRIX_I_V[0][0],UNITY_MATRIX_I_V[1][0],UNITY_MATRIX_I_V[2][0]));
                    ab.x = SAMPLE_TEXTURE2D_LOD(_RampMapTex, sampler_RampMapTex,
                    float2(ab.x*saturate(dot(normal,direction)),.625), 0).r;
                }

                float4 cube = SAMPLE_TEXTURECUBE_LOD(unity_SpecCube0, samplerunity_SpecCube0, reflect(-view,normal),
                                                            roughness*6);

                float alpha = max(1 + unity_SpecCube0_HDR.w * (cube.a - 1), 0);
                float decode = exp2(log2(alpha) * unity_SpecCube0_HDR.y) * unity_SpecCube0_HDR.x;
                float3 cubeColor = cube.rgb * decode * (f0 * ab.y + ab.x);
                cubeColor += baseColor.rgb * _EmissiveIntensity * rmo.a;

                float3 FinalColor = diffuseColorIndirect + diffuseColorMainLight + cubeColor;

                FinalColor = FinalColor * _FinalTint.rgb;


                float2 octNormal = EncodeOctahedronNormal(input.normalWS);

                half bloomWeight = 0.5h - 0.5h * _BloomWeightParam;

                // output.rt1_NormalFlag = half4(octNormal.x, octNormal.y, 0.499h, bloomWeight);
                return float4(FinalColor, 1.0f);
            }
            ENDHLSL
        }
    }
}