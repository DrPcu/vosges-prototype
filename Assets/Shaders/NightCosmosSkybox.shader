Shader "Custom/NightCosmosSkybox"
{
    Properties
    {
        [Header(Sky and Horizon)]
        _ZenithColor ("Zenith Color", Color) = (0.004, 0.007, 0.02, 1)
        _HorizonColor ("Mid Horizon Color", Color) = (0.03, 0.045, 0.08, 1)
        _HorizonGlowColor ("Warm Horizon Glow", Color) = (0.35, 0.22, 0.14, 1)
        _HorizonGlowIntensity ("Horizon Glow Intensity", Range(0.0, 1.0)) = 0.22
        _HorizonExponent ("Horizon Falloff", Range(1, 10)) = 3.8
        _AirglowIntensity ("Airglow Intensity", Range(0.0, 0.2)) = 0.02

        [Header(Moon)]
        _MoonIntensity ("Moon Brightness", Range(0.0, 5.0)) = 2.2
        _MoonSize ("Moon Size", Range(0.005, 0.05)) = 0.018
        _MoonPhase ("Moon Phase", Range(-1.0, 1.0)) = 0.45
        _MoonPitch ("Moon Height (Pitch)", Range(0.0, 1.4)) = 0.42
        _MoonYaw ("Moon Azimuth (Yaw)", Range(-3.14, 3.14)) = 0.4

        [Header(Stars)]
        _StarDensity ("Star Density", Range(0.0, 1.0)) = 0.58
        _StarBrightness ("Star Brightness", Range(0.5, 5.0)) = 2.8
        _TwinkleSpeed ("Twinkle Speed", Range(0.5, 10.0)) = 3.0
        _RotationSpeed ("Sky Rotation Speed", Range(0.0, 0.05)) = 0.0025

        [Header(Milky Way)]
        _MilkyWayColor ("Milky Way Color", Color) = (0.28, 0.38, 0.68, 1)
        _MilkyWayCoreColor ("Milky Way Core Color", Color) = (0.78, 0.56, 0.42, 1)
        _MilkyWayIntensity ("Milky Way Intensity", Range(0.0, 2.5)) = 1.05
        _MilkyWayTilt ("Milky Way Tilt", Range(-1.5, 1.5)) = 0.55

        [Header(Night Clouds)]
        _CloudCoverage ("Cloud Coverage", Range(0.4, 0.85)) = 0.58
        _CloudOpacity ("Cloud Opacity", Range(0.0, 1.0)) = 0.72
        _CloudSpeed ("Cloud Speed", Range(0.0, 0.15)) = 0.018
    }

    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" "RenderPipeline"="UniversalPipeline" }
        Cull Off
        ZWrite Off

        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 viewDir : TEXCOORD0;
            };

            CBUFFER_START(UnityPerMaterial)
                half4 _ZenithColor;
                half4 _HorizonColor;
                half4 _HorizonGlowColor;
                float _HorizonGlowIntensity;
                float _HorizonExponent;
                float _AirglowIntensity;
                float _MoonIntensity;
                float _MoonSize;
                float _MoonPhase;
                float _MoonPitch;
                float _MoonYaw;
                float _StarDensity;
                float _StarBrightness;
                float _TwinkleSpeed;
                float _RotationSpeed;
                half4 _MilkyWayColor;
                half4 _MilkyWayCoreColor;
                float _MilkyWayIntensity;
                float _MilkyWayTilt;
                float _CloudCoverage;
                float _CloudOpacity;
                float _CloudSpeed;
            CBUFFER_END

            float3 hash33(float3 p3)
            {
                p3 = frac(p3 * float3(0.1031, 0.1030, 0.0973));
                p3 += dot(p3, p3.yxz + 33.33);
                return frac((p3.xxy + p3.yxx) * p3.zyx);
            }

            float hash31(float3 p3)
            {
                p3 = frac(p3 * 0.1031);
                p3 += dot(p3, p3.zyx + 31.32);
                return frac((p3.x + p3.y) * p3.z);
            }

            float noise3D(float3 x)
            {
                float3 i = floor(x);
                float3 f = frac(x);
                f = f * f * (3.0 - 2.0 * f);

                return lerp(
                    lerp(
                        lerp(hash31(i + float3(0,0,0)), hash31(i + float3(1,0,0)), f.x),
                        lerp(hash31(i + float3(0,1,0)), hash31(i + float3(1,1,0)), f.x),
                        f.y
                    ),
                    lerp(
                        lerp(hash31(i + float3(0,0,1)), hash31(i + float3(1,0,1)), f.x),
                        lerp(hash31(i + float3(0,1,1)), hash31(i + float3(1,1,1)), f.x),
                        f.y
                    ),
                    f.z
                );
            }

            float fbm(float3 p)
            {
                float v = 0.0;
                float a = 0.5;
                for (int i = 0; i < 4; i++)
                {
                    v += a * noise3D(p);
                    p = p * 2.04 + float3(13.1, 7.7, 5.3);
                    a *= 0.5;
                }
                return v;
            }

            float3 rotateAroundAxis(float3 v, float3 axis, float angle)
            {
                axis = normalize(axis);
                float s = sin(angle);
                float c = cos(angle);
                return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
            }

            half3 starLayer(float3 dir, float scale, float threshold, float horizonAmount, float pixelFootprint, float brightnessPower)
            {
                float3 p = dir * scale;
                float3 id = floor(p);
                float3 f = frac(p) - 0.5;

                float3 rnd = hash33(id);
                if (rnd.x < threshold) return 0;

                float3 offset = (rnd - 0.5) * 0.55;
                float dist = length(f - offset);

                float size = lerp(0.025, 0.075, rnd.y);
                float cellFootprint = pixelFootprint * scale;
                float edge = max(size, cellFootprint * 0.9);
                float star = smoothstep(edge, 0.0, dist);
                star = pow(star, 2.2) * (size / edge);

                float mag = lerp(0.15, 1.9, pow(rnd.y, brightnessPower));

                float tBase = _Time.y * _TwinkleSpeed * (0.55 + rnd.z * 1.45) + rnd.x * 100.0;
                float chromaShift = pow(horizonAmount, 2.0) * 1.5;
                float3 twinkleRGB = float3(
                    sin(tBase - chromaShift),
                    sin(tBase),
                    sin(tBase + chromaShift)
                );
                float twinkleAmp = lerp(0.12, 0.72, horizonAmount);
                float3 twinkle = 1.0 - twinkleAmp + twinkleAmp * twinkleRGB;

                half3 coolStar = half3(0.75, 0.86, 1.0);
                half3 warmStar = half3(1.0, 0.88, 0.72);
                half3 starColor = lerp(coolStar, warmStar, rnd.z);
                half3 extinctColor = half3(1.0, 0.55, 0.25);
                starColor = lerp(starColor, extinctColor, pow(horizonAmount, 1.8) * 0.8);

                return starColor * star * twinkle * mag;
            }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                OUT.positionHCS = TransformObjectToHClip(IN.positionOS.xyz);
                OUT.viewDir = IN.positionOS.xyz;
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 rawDir = normalize(IN.viewDir);
                float pixelFootprint = length(fwidth(rawDir));

                // 1. Градиент неба + узкая полоса строго над горизонтом
                float up = saturate(rawDir.y);
                float horizonFactor = pow(1.0 - up, _HorizonExponent);
                half3 skyCol = lerp(_ZenithColor.rgb, _HorizonColor.rgb, horizonFactor);

                float belowHorizonFade = smoothstep(-0.03, 0.015, rawDir.y);
                float lowHorizonGlow = exp(-up * 28.0) * belowHorizonFade * _HorizonGlowIntensity;
                skyCol += _HorizonGlowColor.rgb * lowHorizonGlow;

                // Всё, что ниже горизонта, уводим в темноту
                skyCol = lerp(_ZenithColor.rgb * 0.4, skyCol, smoothstep(-0.06, 0.0, rawDir.y));

                float airglowBand = exp(-pow((rawDir.y - 0.14) * 12.0, 2.0));
                skyCol += half3(0.05, 0.14, 0.10) * airglowBand * _AirglowIntensity;

                float atmosphereMask = smoothstep(0.01, 0.22, rawDir.y);

                // 2. Вращение небесной сферы
                float3 skyDir = rotateAroundAxis(rawDir, float3(0.0, 0.78, 0.62), _Time.y * _RotationSpeed);

                // 3. Млечный Путь с выраженным пылевым разломом
                float c = cos(_MilkyWayTilt);
                float s = sin(_MilkyWayTilt);
                float3 mwDir = float3(skyDir.x * c - skyDir.y * s, skyDir.x * s + skyDir.y * c, skyDir.z);

                float warp = (fbm(mwDir * 2.4) - 0.5) * 0.38;
                float band = exp(-abs(mwDir.x + warp) * 5.8);
                float coreBand = exp(-abs(mwDir.x + warp) * 14.0);

                float clouds = fbm(mwDir * 4.2 + float3(warp, 0.0, -warp));
                float dustLanes = fbm(mwDir * 9.0 + float3(4.2, 1.8, 9.1));

                float dustMask = smoothstep(0.38, 0.66, dustLanes) * coreBand;
                float mwShape = band * smoothstep(0.26, 0.80, clouds) * (1.0 - dustMask * 0.88);

                half3 mwColor = lerp(_MilkyWayColor.rgb, _MilkyWayCoreColor.rgb, coreBand * smoothstep(0.32, 0.72, clouds));
                skyCol += mwColor * mwShape * _MilkyWayIntensity * atmosphereMask;

                // 4. Звёзды + плотная россыпь внутри Млечного Пути
                float d = _StarDensity;
                half3 stars = 0;
                stars += starLayer(skyDir, 240.0, lerp(0.96, 0.82, d), horizonFactor, pixelFootprint, 3.0) * 0.35;
                stars += starLayer(skyDir, 120.0, lerp(0.97, 0.86, d), horizonFactor, pixelFootprint, 3.5) * 0.85;
                stars += starLayer(skyDir, 48.0,  lerp(0.985, 0.92, d), horizonFactor, pixelFootprint, 2.5) * 1.65;
                stars += starLayer(skyDir, 310.0, 0.64, horizonFactor, pixelFootprint, 2.2) * mwShape * 1.85;

                skyCol += stars * _StarBrightness * atmosphereMask;

                // 5. Процедурная Луна с фазой, пепельным светом и ореолом
                float3 moonDir = normalize(float3(
                    cos(_MoonPitch) * sin(_MoonYaw),
                    sin(_MoonPitch),
                    cos(_MoonPitch) * cos(_MoonYaw)
                ));
                float moonCos = dot(rawDir, moonDir);
                float moonHalo = pow(saturate(moonCos), 48.0) * 0.18 + pow(saturate(moonCos), 280.0) * 0.35;
                skyCol += half3(0.55, 0.68, 0.90) * moonHalo * _MoonIntensity * atmosphereMask;

                float3 moonRight = normalize(cross(float3(0, 1, 0), moonDir));
                float3 moonUp = cross(moonDir, moonRight);
                float2 moonUV = float2(dot(rawDir - moonDir, moonRight), dot(rawDir - moonDir, moonUp)) / _MoonSize;
                float r2 = dot(moonUV, moonUV);

                if (r2 < 1.0 && moonCos > 0.0)
                {
                    float z = sqrt(max(0.0, 1.0 - r2));
                    float3 moonNormal = float3(moonUV.x, moonUV.y, z);
                    float3 phaseLight = normalize(float3(_MoonPhase, 0.2, 1.0 - abs(_MoonPhase)));
                    float ndotl = smoothstep(-0.08, 0.22, dot(moonNormal, phaseLight));

                    float craters = fbm(moonNormal * 5.5) * 0.35 + 0.75;
                    float limb = smoothstep(1.0, 0.92, sqrt(r2));

                    half3 moonSurface = half3(0.85, 0.90, 1.0) * craters * (0.04 + ndotl * _MoonIntensity);
                    skyCol = lerp(skyCol, skyCol * 0.25 + moonSurface, limb * atmosphereMask);
                }

                // 6. Читаемые слоистые облака (тёмные силуэты сверху + подсветка снизу и от луны)
                if (rawDir.y > 0.005)
                {
                    float2 cloudUV = rawDir.xz / (rawDir.y + 0.14);
                    cloudUV += float2(_Time.y * _CloudSpeed, _Time.y * _CloudSpeed * 0.28);

                    float2 stretchedUV = float2(cloudUV.x * 0.65, cloudUV.y * 1.45);
                    float n1 = fbm(float3(stretchedUV * 1.1, 0.0));
                    float n2 = fbm(float3(stretchedUV * 2.5 + float2(3.1, 7.4), 1.5));
                    float cloudShape = smoothstep(_CloudCoverage, _CloudCoverage + 0.20, n1 * 0.68 + n2 * 0.32);
                    cloudShape *= smoothstep(0.005, 0.09, rawDir.y) * _CloudOpacity;

                    half3 darkCloud = _ZenithColor.rgb * 0.35;
                    half3 litCloud = _HorizonGlowColor.rgb * 0.55 + half3(0.25, 0.35, 0.55) * pow(saturate(moonCos), 12.0) * _MoonIntensity * 0.4;
                    half3 cloudCol = lerp(darkCloud, litCloud, saturate(lowHorizonGlow * 1.4 + pow(saturate(moonCos), 8.0) * 0.5));

                    skyCol = lerp(skyCol, cloudCol, cloudShape);
                }

                return half4(skyCol, 1.0);
            }
            ENDHLSL
        }
    }
}