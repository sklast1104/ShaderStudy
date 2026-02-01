Shader "Custom/ToonShader"
{
    Properties
    {
        _BaseMap("Base Map", 2D) = "white" {}
        _SSSMap("SSS Map", 2D) = "black" {}
        _ILM("ILM Map", 2D) = "gray" {}
        _DetailMap("Detail Map", 2D) = "white" {}

        [Header(Toon Diffuse)]
        _ToonThresHold("Toon ThresHold", Range(0, 1)) = 0.5
        _ToonHardness("Toon Hardness", Float) = 20.0

        [Header(Specular)]
        _SpecSize("Spec Size", Range(0, 1)) = 0.1
        _SpecHardness("Spec Hardness", Float) = 500.0
        _SpecIntensity("Spec Intensity", Range(0, 5)) = 1.0
        _SpecColor("Spec Color", Color) = (1, 1, 1, 1)

        [Header(Outline)]
        _OutlineWidth("Outline Width", Range(0, 10)) = 1.0
        _OutlineColor("Outline Color", Color) = (0, 0, 0, 1)

        [Header(Rim Light)]
        _RimLightDir("Rim Light Direction", Vector) = (1, 0, -1, 0)
        _RimLightColor("Rim Light Color", Color) = (1, 1, 1, 1)

        [Header(Skin and Face)]
        [Toggle(_ISSKIN)] _IsSkin("Is Skin", Float) = 0
        [Toggle(_ISFACE)] _IsFace("Is Face", Float) = 0
        _SkinShadowTintColor("Skin Shadow Tint", Color) = (1.0, 0.8, 0.8, 1.0)
        _FaceShadowTintColor("Face Shadow Tint", Color) = (1.0, 0.9, 0.9, 1.0)
        _SkinFaceBrightness("Shadow Brightness", Range(0, 1)) = 1.0

        [Header(Debug Composition)]
        [Toggle] _ShowDiffuse("Show Diffuse", Float) = 1
        [Toggle] _ShowSpecular("Show Specular", Float) = 1
        [Toggle] _ShowRim("Show Rim", Float) = 1
        [Toggle] _ShowInnerLine("Show InnerLine", Float) = 1

        [Header(Debug Analysis)]
        [KeywordEnum(None, BaseColor, SSSColor, ILM_R, ILM_G, ILM_B, ILM_A, Shadow, VertexAO, Normals, HalfLambert, ToonDiffuse)]
        _DebugMode("Debug Mode", Float) = 0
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
            Name "ForwardLit"
            // [URP] LightMode 태그 필수
            // [Built-in] Tags { "LightMode" = "ForwardBase" }
            Tags { "LightMode" = "UniversalForward" }

            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            // [URP] 라이팅/섀도우 키워드
            // [Built-in] #pragma multi_compile_fwdbase
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile _ _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _FORWARD_PLUS

            // Skin/Face Keywords
            #pragma shader_feature_local _ISSKIN
            #pragma shader_feature_local _ISFACE

            // Debug Toggle Keywords (Composition)
            #pragma shader_feature_local _SHOWDIFFUSE_ON
            #pragma shader_feature_local _SHOWSPECULAR_ON
            #pragma shader_feature_local _SHOWRIM_ON
            #pragma shader_feature_local _SHOWINNERLINE_ON

            // Debug Mode Keywords (Analysis)
            #pragma shader_feature_local _DEBUGMODE_NONE _DEBUGMODE_BASECOLOR _DEBUGMODE_SSSCOLOR _DEBUGMODE_ILM_R _DEBUGMODE_ILM_G _DEBUGMODE_ILM_B _DEBUGMODE_ILM_A _DEBUGMODE_SHADOW _DEBUGMODE_VERTEXAO _DEBUGMODE_NORMALS _DEBUGMODE_HALFLAMBERT _DEBUGMODE_TOONDIFFUSE

            // [URP] URP 전용 셰이더 라이브러리
            // [Built-in] #include "UnityCG.cginc"
            // [Built-in] #include "AutoLight.cginc"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            // [URP] 구조체 네이밍 컨벤션: Attributes, Varyings
            // [Built-in] appdata, v2f
            struct Attributes
            {
                float4 positionOS : POSITION;   // [Built-in] float4 vertex : POSITION;
                float2 uv : TEXCOORD0;          // [Built-in] float2 texcoord0 : TEXCOORD0;
                float2 uv2 : TEXCOORD1;         // 두 번째 UV (Detail Map용)
                float3 normalOS : NORMAL;       // [Built-in] float3 normal : NORMAL;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;  // [Built-in] float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float2 uv2 : TEXCOORD1;           // 두 번째 UV (Detail Map용)
                float3 positionWS : TEXCOORD2;    // [Built-in] float3 pos_world : TEXCOORD1;
                float3 normalWS : TEXCOORD3;      // [Built-in] float3 normal_world : TEXCOORD2;
                float4 vertex_color : TEXCOORD4;
            };

            // [URP] 텍스처 매크로
            // [Built-in] sampler2D _BaseMap;
            TEXTURE2D(_BaseMap);
            TEXTURE2D(_SSSMap);
            TEXTURE2D(_ILM);
            TEXTURE2D(_DetailMap);
            SAMPLER(sampler_linear_repeat);

            // [URP] 모든 머티리얼 프로퍼티는 CBUFFER 안에 선언해야 SRP Batcher 호환
            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _SSSMap_ST;
                float4 _DetailMap_ST;
                float _ToonThresHold;
                float _ToonHardness;
                float _SpecSize;
                float _SpecHardness;
                float _SpecIntensity;
                float4 _SpecColor;
                float _OutlineWidth;
                float4 _OutlineColor;
                float4 _RimLightDir;
                float4 _RimLightColor;
                // Skin/Face
                float4 _SkinShadowTintColor;
                float4 _FaceShadowTintColor;
                float _SkinFaceBrightness;
            CBUFFER_END

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                VertexPositionInputs posInputs = GetVertexPositionInputs(IN.positionOS.xyz);
                OUT.positionCS = posInputs.positionCS;
                OUT.positionWS = posInputs.positionWS;

                VertexNormalInputs normInputs = GetVertexNormalInputs(IN.normalOS);
                OUT.normalWS = normInputs.normalWS;

                OUT.uv = TRANSFORM_TEX(IN.uv, _BaseMap);
                OUT.uv2 = TRANSFORM_TEX(IN.uv2, _DetailMap);  // 두 번째 UV
                OUT.vertex_color = IN.color;

                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                half2 uv1 = IN.uv.xy;
                float3 normalDir = normalize(IN.normalWS);
                float3 viewDir = normalize(_WorldSpaceCameraPos - IN.positionWS);

                float4 shadowCoord = TransformWorldToShadowCoord(IN.positionWS);
                Light mainLight = GetMainLight(shadowCoord);
                float3 lightDir = normalize(mainLight.direction);
                float shadow = mainLight.shadowAttenuation;  // 0 = 그림자, 1 = 밝음

                half4 base_map = SAMPLE_TEXTURE2D(_BaseMap, sampler_linear_repeat, IN.uv);
                half3 base_color = base_map.rgb;

                half4 sss_map = SAMPLE_TEXTURE2D(_SSSMap, sampler_linear_repeat, IN.uv);
                half3 sss_color = sss_map.rgb;
                half1 sss_alpha = sss_map.a;

                // [URP] 텍스처 샘플링
                // [Built-in] half4 ilm_map = tex2D(_ILM, uv1);
                half4 ilm_map = SAMPLE_TEXTURE2D(_ILM, sampler_linear_repeat, uv1);
                float spec_intensity = ilm_map.r;
                float diffuse_control = ilm_map.g * 2.0 - 1.0;
                float spec_size = ilm_map.b;
                float iner_line = ilm_map.a;

                float ao = IN.vertex_color.r;

                half NdotL = dot(normalDir, lightDir);
                half half_lambert = (NdotL + 1.0) * 0.5;
                half lambert_term = half_lambert * ao + diffuse_control;
                lambert_term *= shadow;
                half toon_diffuse = saturate((lambert_term - _ToonThresHold) * _ToonHardness);

                // ========== SKIN/FACE SHADOW COLOR ==========
                // 기본값: SSS 맵 사용
                half3 shadow_color = sss_color;

                // Skin: 베이스컬러 × Tint (1.0, 0.8, 0.8) × Brightness
                #if defined(_ISSKIN)
                    shadow_color = base_color * _SkinShadowTintColor.rgb * _SkinFaceBrightness;
                #endif

                // Face: 베이스컬러 × Tint (1.0, 0.9, 0.9) × Brightness (Skin보다 우선)
                #if defined(_ISFACE)
                    shadow_color = base_color * _FaceShadowTintColor.rgb * _SkinFaceBrightness;
                #endif

                half3 final_diffuse = lerp(shadow_color, base_color, toon_diffuse) * mainLight.color;

                // ========== SPECULAR (튜토리얼 기준) ==========
                // NdotV (Half-Lambert 스타일)
                float NdotV = (dot(normalDir, viewDir) + 1.0) * 0.5;
                float spec_term = NdotV * ao + diffuse_control;
                spec_term = half_lambert * 0.9 + spec_term * 0.1;
                half toon_spec = saturate((spec_term - (1.0 - spec_size * _SpecSize)) * 500);
                half3 spec_color = (_SpecColor.rgb + base_color) * 0.5;
                half3 final_spec = toon_spec * spec_color * spec_intensity;

                // ========== INNER LINE (ILM.A) + DETAIL MAP ==========
                // iner_line: 1.0 = 일반 영역, 0.0 = 라인 영역
                half3 inner_line_color = lerp(base_color * 0.2, float3(1.0, 1.0, 1.0), iner_line);
                half3 detail_color = SAMPLE_TEXTURE2D(_DetailMap, sampler_linear_repeat, IN.uv2).rgb;  // 두 번째 UV로 Detail 텍스처
                detail_color = lerp(base_color * 0.2, float3(1.0, 1.0, 1.0), detail_color);
                half3 final_line = inner_line_color * inner_line_color * detail_color;

                // ========== RIM LIGHT (카메라 공간 기반, 튜토리얼 기준) ==========
                float3 lightDir_rim = normalize(mul((float3x3)UNITY_MATRIX_I_V, _RimLightDir.xyz));
                half NdotL_rim = (dot(normalDir, lightDir_rim) + 1.0) * 0.5;
                half rimlight_term = NdotL_rim + diffuse_control;
                half toon_rim = saturate((rimlight_term - _ToonThresHold) * 20.0);
                half3 rim_color = (_RimLightColor.rgb + base_color) * 0.5 * sss_alpha;
                float base_mask = base_map.a;
                half3 final_rimlight = toon_rim * rim_color * base_mask * toon_diffuse * _RimLightColor.a;

                // ========== ADDITIONAL LIGHTS (Point/Spot) - Forward+ 호환 ==========
                half3 additional_diffuse = half3(0, 0, 0);
                half3 additional_spec = half3(0, 0, 0);

                #if defined(_ADDITIONAL_LIGHTS)
                // Forward+용 screen space UV
                float2 normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(IN.positionCS);

                // InputData 설정 (Forward+ 클러스터 조회용)
                InputData inputData = (InputData)0;
                inputData.positionWS = IN.positionWS;
                inputData.normalizedScreenSpaceUV = normalizedScreenSpaceUV;

                // LIGHT_LOOP_BEGIN/END: Forward와 Forward+ 자동 처리
                uint pixelLightCount = GetAdditionalLightsCount();
                LIGHT_LOOP_BEGIN(pixelLightCount)
                    Light addLight = GetAdditionalLight(lightIndex, IN.positionWS, 1.0);
                    float3 addLightDir = normalize(addLight.direction);
                    // 거리 감쇠 + 그림자 감쇠 적용
                    half3 addLightColor = addLight.color * addLight.distanceAttenuation * addLight.shadowAttenuation;

                    // Toon Diffuse for additional light (Skin/Face shadow_color 사용)
                    half add_NdotL = dot(normalDir, addLightDir);
                    half add_half_lambert = (add_NdotL + 1.0) * 0.5;
                    half add_lambert_term = add_half_lambert * ao + diffuse_control;
                    half add_toon_diffuse = saturate((add_lambert_term - _ToonThresHold) * _ToonHardness);
                    half3 add_diffuse = lerp(shadow_color, base_color, add_toon_diffuse) * addLightColor;
                    additional_diffuse += add_diffuse;

                    // Toon Specular for additional light
                    float add_spec_term = add_half_lambert * 0.9 + spec_term * 0.1;
                    half add_toon_spec = saturate((add_spec_term - (1.0 - spec_size * _SpecSize)) * 500);
                    half3 add_spec = add_toon_spec * spec_color * spec_intensity * addLightColor;
                    additional_spec += add_spec;
                LIGHT_LOOP_END
                #endif

                // ========== DEBUG MODE (Analysis) ==========
                #if defined(_DEBUGMODE_BASECOLOR)
                    return float4(base_color, 1.0);
                #elif defined(_DEBUGMODE_SSSCOLOR)
                    return float4(sss_color, 1.0);
                #elif defined(_DEBUGMODE_ILM_R)
                    return float4(float3(spec_intensity, spec_intensity, spec_intensity), 1.0);
                #elif defined(_DEBUGMODE_ILM_G)
                    return float4(ilm_map.ggg, 1.0);
                #elif defined(_DEBUGMODE_ILM_B)
                    return float4(float3(spec_size, spec_size, spec_size), 1.0);
                #elif defined(_DEBUGMODE_ILM_A)
                    return float4(float3(iner_line, iner_line, iner_line), 1.0);
                #elif defined(_DEBUGMODE_SHADOW)
                    return float4(float3(shadow, shadow, shadow), 1.0);
                #elif defined(_DEBUGMODE_VERTEXAO)
                    return float4(float3(ao, ao, ao), 1.0);
                #elif defined(_DEBUGMODE_NORMALS)
                    return float4(normalDir * 0.5 + 0.5, 1.0);
                #elif defined(_DEBUGMODE_HALFLAMBERT)
                    return float4(float3(half_lambert, half_lambert, half_lambert), 1.0);
                #elif defined(_DEBUGMODE_TOONDIFFUSE)
                    return float4(float3(toon_diffuse, toon_diffuse, toon_diffuse), 1.0);
                #endif

                // ========== FINAL (Toggle Additive) ==========
                half3 final_color = half3(0, 0, 0);

                #if defined(_SHOWDIFFUSE_ON)
                    final_color += final_diffuse + additional_diffuse;
                #endif
                #if defined(_SHOWSPECULAR_ON)
                    final_color += final_spec + additional_spec;
                #endif
                #if defined(_SHOWRIM_ON)
                    final_color += final_rimlight;
                #endif
                #if defined(_SHOWINNERLINE_ON)
                    final_color *= final_line;
                #endif

                return float4(final_color, 1.0);
            }
            ENDHLSL
        }

        // ========== OUTLINE PASS ==========
        Pass
        {
            Name "Outline"
            Tags { "LightMode" = "SRPDefaultUnlit" }

            Cull Front  // 앞면 컬링 → 뒷면만 렌더링
            ZWrite On

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 vertex_color : TEXCOORD1;
            };

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_linear_repeat);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _SSSMap_ST;
                float4 _DetailMap_ST;
                float _ToonThresHold;
                float _ToonHardness;
                float _SpecSize;
                float _SpecHardness;
                float _SpecIntensity;
                float4 _SpecColor;
                float _OutlineWidth;
                float4 _OutlineColor;
                float4 _RimLightDir;
                float4 _RimLightColor;
                // Skin/Face
                float4 _SkinShadowTintColor;
                float4 _FaceShadowTintColor;
                float _SkinFaceBrightness;
            CBUFFER_END

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                // [튜토리얼] View Space에서 아웃라인 확장
                // 1) Object → View 위치 변환
                float3 pos_view = TransformWorldToView(TransformObjectToWorld(IN.positionOS.xyz));

                // 2) Normal → World → View 방향 변환
                float3 normal_world = TransformObjectToWorldNormal(IN.normalOS);
                float3 outline_dir = normalize(mul((float3x3)UNITY_MATRIX_V, normal_world));

                // 3) View Space에서 노멀 방향으로 확장
                pos_view += outline_dir * _OutlineWidth * 0.001;

                // 4) View → Clip 변환
                OUT.positionCS = mul(UNITY_MATRIX_P, float4(pos_view, 1.0));

                OUT.uv = TRANSFORM_TEX(IN.uv, _BaseMap);
                OUT.vertex_color = IN.color;
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                // [튜토리얼] BaseMap 기반 동적 아웃라인 색상
                float3 basecolor = SAMPLE_TEXTURE2D(_BaseMap, sampler_linear_repeat, IN.uv).xyz;

                // 채도 높은 버전 추출
                half maxComponent = max(max(basecolor.r, basecolor.g), basecolor.b) - 0.004;
                half3 saturatedColor = step(maxComponent.rrr, basecolor) * basecolor;
                saturatedColor = lerp(basecolor.rgb, saturatedColor, 0.6);

                // 최종 아웃라인 색상
                half3 outlineColor = 0.8 * saturatedColor * basecolor * _OutlineColor.xyz;

                return float4(outlineColor, 1.0);
            }
            ENDHLSL
        }
    }

    FallBack "Universal Render Pipeline/Lit"
}
