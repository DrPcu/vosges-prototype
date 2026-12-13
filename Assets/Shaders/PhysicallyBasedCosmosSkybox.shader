Shader "Custom/PhysicallyBasedAtmosphereSkybox"
{
    Properties
    {
        [Header(Sun and Atmosphere Physics)]
        _SunPitch ("Sun Elevation (Rad)", Range(-1.57, 1.57)) = 0.38
        _SunYaw ("Sun Azimuth (Rad)", Range(-3.1416, 3.1416)) = 0.25
        _SunIntensity ("Sun Intensity", Range(0.0, 30.0)) = 20.0
        _SunDiskSize ("Sun Angular Radius", Range(0.004, 0.03)) = 0.0095
        _SunAureoleStrength ("Morning Sun Mie Aureole", Range(0.0, 3.0)) = 1.15
        _Exposure ("Sky Exposure", Range(0.2, 3.0)) = 1.05
        [Toggle] _ApplyInternalACES ("Internal ACES (Off for URP Volume)", Float) = 0.0
        _AtmosphereThickness ("Rayleigh Thickness", Range(0.2, 2.5)) = 1.1
        _HazeDensity ("Mie Aerosol Haze", Range(0.0, 3.0)) = 0.45
        _OzoneStrength ("Ozone Twilight Blue/Violet", Range(0.0, 3.0)) = 1.25

        [Header(Volumetric Anime Clouds)]
        [NoScaleOffset] _CloudNoiseTex ("Cloud 3D Noise Texture (RGBA)", 3D) = "white" {}
        _CloudCoverage ("Cloud Coverage", Range(0.0, 1.0)) = 0.54
        _CloudDensity ("Cloud Density", Range(0.2, 4.0)) = 2.4
        _CloudScale ("Cloud Scale", Range(0.3, 3.0)) = 1.0
        _CloudEdgeSharpness ("Anime Edge Crispness", Range(0.03, 0.5)) = 0.12
        _CloudSpeed ("Wind Speed", Range(0.0, 0.15)) = 0.012
        _CloudMorphSpeed ("Cloud Morph Speed", Range(0.0, 0.1)) = 0.006
        _CloudSilverLining ("Silver Lining Intensity", Range(0.0, 3.0)) = 1.15
        _CirrusIntensity ("High Cirrus Streaks", Range(0.0, 1.5)) = 0.35

        [Header(Night Sky Palette)]
        _ZenithColor ("Night Zenith Color", Color) = (0.045, 0.015, 0.095, 1)
        _HorizonColor ("Night Horizon Color", Color) = (0.12, 0.03, 0.22, 1)
        _HorizonGlowColor ("Night Horizon Airglow", Color) = (0.28, 0.16, 0.14, 1)
        _HorizonGlowIntensity ("Night Horizon Glow", Range(0.0, 1.0)) = 0.18
        _AirglowIntensity ("Green Airglow Band", Range(0.0, 0.2)) = 0.025

        [Header(Moon)]
        _MoonIntensity ("Moon Brightness", Range(0.0, 5.0)) = 1.65
        _MoonSize ("Moon Size", Range(0.005, 0.05)) = 0.0165
        [Toggle] _AutoMoonPhase ("Physical Phase from Sun", Float) = 1.0
        _MoonPhase ("Manual Moon Phase", Range(-1.0, 1.0)) = 0.45
        _MoonPitch ("Moon Elevation (Rad)", Range(-1.57, 1.57)) = 0.47
        _MoonYaw ("Moon Azimuth (Rad)", Range(-3.1416, 3.1416)) = -1.3

        [Header(Stars and Milky Way)]
        _StarDensity ("Star Density", Range(0.0, 1.0)) = 0.78
        _StarBrightness ("Star Brightness", Range(0.5, 5.0)) = 2.85
        _TwinkleSpeed ("Twinkle Speed", Range(0.5, 10.0)) = 4.2
        _RotationSpeed ("Celestial Rotation Speed", Range(0.0, 0.05)) = 0.0018
        _MilkyWayColor ("Milky Way Color", Color) = (0.28, 0.38, 0.68, 1)
        _MilkyWayCoreColor ("Milky Way Core Color", Color) = (0.78, 0.56, 0.42, 1)
        _MilkyWayIntensity ("Milky Way Intensity", Range(0.0, 2.5)) = 0.95
        _MilkyWayTilt ("Milky Way Tilt", Range(-1.5, 1.5)) = 0.55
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

            TEXTURE3D(_CloudNoiseTex);
            SAMPLER(sampler_CloudNoiseTex);

            CBUFFER_START(UnityPerMaterial)
                float _SunPitch;
                float _SunYaw;
                float _SunIntensity;
                float _SunDiskSize;
                float _SunAureoleStrength;
                float _Exposure;
                float _ApplyInternalACES;
                float _AtmosphereThickness;
                float _HazeDensity;
                float _OzoneStrength;

                float _CloudCoverage;
                float _CloudDensity;
                float _CloudScale;
                float _CloudEdgeSharpness;
                float _CloudSpeed;
                float _CloudMorphSpeed;
                float _CloudSilverLining;
                float _CirrusIntensity;

                half4 _ZenithColor;
                half4 _HorizonColor;
                half4 _HorizonGlowColor;
                float _HorizonGlowIntensity;
                float _AirglowIntensity;

                float _MoonIntensity;
                float _MoonSize;
                float _AutoMoonPhase;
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
            CBUFFER_END

            half3 acesFilmic(half3 x)
            {
                x *= 0.85;
                half a = 2.51h;
                half b = 0.03h;
                half c = 2.43h;
                half d = 0.59h;
                half e = 0.14h;
                return saturate((x * (a * x + b)) / (x * (c * x + d) + e));
            }

            float interleavedGradientNoise(float2 pixelPos)
            {
                float3 magic = float3(0.06711056, 0.00583715, 52.9829189);
                return frac(magic.z * frac(dot(pixelPos, magic.xy)));
            }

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

            // Быстрая выборка 3D-текстуры (вместо математического 3D-шума)
            half4 sampleNoiseTex(float3 coord)
            {
                return SAMPLE_TEXTURE3D_LOD(_CloudNoiseTex, sampler_CloudNoiseTex, coord, 0);
            }

            float3 rotateAroundAxis(float3 v, float3 axis, float angle)
            {
                axis = normalize(axis);
                float s = sin(angle);
                float c = cos(angle);
                return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
            }

            float2 raySphere(float3 ro, float3 rd, float rad)
            {
                float b = dot(ro, rd);
                float c = dot(ro, ro) - rad * rad;
                float h = b * b - c;
                if (h < 0.0) return float2(-1.0, -1.0);
                h = sqrt(h);
                return float2(-b - h, -b + h);
            }

            // Аппаратная выборка знакового поля облаков из Texture3D
            float sampleCloudSignedField(float3 worldPos, float heightFrac, float3 windOffset, out float3 outWp, out float outLocalH)
            {
                outWp = 0.0;
                outLocalH = 0.0;

                // Масштаб под тайловую Texture3D (1 период = ~5500 мировых единиц)
                float3 p = (worldPos + windOffset) * (0.00018 * _CloudScale);
                float3 shearedP = float3(p.x * 0.74 + p.z * 0.46, p.y * 1.05, p.z * 0.74 - p.x * 0.46);

                half4 macroTex = sampleNoiseTex(shearedP * 0.28);
                float3 macroWarp = (float3(macroTex.r, macroTex.a, macroTex.g) - 0.5) * 0.34;
                float3 mp = shearedP + macroWarp;

                half4 weatherTex = sampleNoiseTex(mp * 0.24);
                float weatherMap = weatherTex.r * 0.65 + weatherTex.a * 0.35;

                float coverageThreshold = lerp(0.75, 0.22, _CloudCoverage);
                float macroMask = smoothstep(coverageThreshold - 0.12, coverageThreshold + 0.14, weatherMap);
                if (macroMask <= 0.001) return -0.25;

                float towerHeight = lerp(0.32, 1.0, saturate(weatherMap * 1.45 - 0.18));
                float localH = heightFrac / max(0.28, towerHeight);
                if (localH > 1.0) return -0.25;

                float bottomFlat = smoothstep(0.0, 0.11, localH);
                float topRound = smoothstep(1.0, 0.24, localH);
                float heightProfile = bottomFlat * topRound;

                float maxPossible = heightProfile * macroMask;
                if (maxPossible <= 0.165) return maxPossible - 0.165;

                float3 detailWarp = (float3(macroTex.a, macroTex.b, macroTex.r) - 0.5) * 0.11;
                float3 wp = p + macroWarp * 0.65 + detailWarp;

                half4 bodyTex = sampleNoiseTex(wp * 0.90 + float3(0.0, -localH * 0.12, 0.0));
                float bodyFbm = bodyTex.r;
                float billows = bodyTex.g;
                float billowWeight = lerp(0.28, 0.58, localH);

                float structure = lerp(bodyFbm, billows, billowWeight) * maxPossible;

                outWp = wp;
                outLocalH = localH;
                return structure - 0.16;
            }

            float evaluateCloudDensity(float signedField, float3 wp, float localH)
            {
                half4 detailTex = sampleNoiseTex(wp * 2.15 + float3(0.17, -0.23, 0.41));
                float fineBillows = detailTex.b;
                float crispWisps = detailTex.a;
                float erosion = lerp(1.0 - crispWisps, 1.0 - fineBillows, 0.35 + localH * 0.55);

                float sculpted = signedField - erosion * 0.075 * (1.0 - saturate(signedField * 3.0));
                float crispWidth = max(0.03, _CloudEdgeSharpness * 0.55);
                return saturate(sculpted / crispWidth);
            }

            float sampleCloudShadow(float3 worldPos, float heightFrac, float3 windOffset)
            {
                float3 p = (worldPos + windOffset) * (0.00018 * _CloudScale);
                float3 shearedP = float3(p.x * 0.74 + p.z * 0.46, p.y * 1.05, p.z * 0.74 - p.x * 0.46);

                half4 macroTex = sampleNoiseTex(shearedP * 0.28);
                float3 macroWarp = (float3(macroTex.r, macroTex.a, macroTex.g) - 0.5) * 0.34;
                float3 mp = shearedP + macroWarp;

                half4 weatherTex = sampleNoiseTex(mp * 0.24);
                float weatherMap = weatherTex.r * 0.65 + weatherTex.a * 0.35;

                float coverageThreshold = lerp(0.75, 0.22, _CloudCoverage);
                float macroMask = smoothstep(coverageThreshold - 0.12, coverageThreshold + 0.14, weatherMap);
                if (macroMask <= 0.001) return 0.0;

                float towerHeight = lerp(0.32, 1.0, saturate(weatherMap * 1.45 - 0.18));
                float localH = heightFrac / max(0.28, towerHeight);
                if (localH > 1.0) return 0.0;

                float heightProfile = smoothstep(0.0, 0.11, localH) * smoothstep(1.0, 0.24, localH);
                float maxPossible = heightProfile * macroMask;
                if (maxPossible <= 0.165) return 0.0;

                float3 wp = p + macroWarp * 0.65;
                half4 bodyTex = sampleNoiseTex(wp * 0.90 + float3(0.0, -localH * 0.12, 0.0));
                float structure = lerp(bodyTex.r, bodyTex.g, lerp(0.28, 0.58, localH)) * maxPossible;
                return saturate((structure - 0.16) * 4.5);
            }

            half3 evaluatePainterlySky(float3 dir, float3 sunDir, out float dayMaskOut, out float sunsetMaskOut, out half3 horizonColOut)
            {
                float sunY = sunDir.y;
                float up = saturate(dir.y);

                float dayFactor = smoothstep(-0.02, 0.24, sunY);
                float sunsetFactor = exp(-pow((sunY - 0.01) * 9.0, 2.0));

                half3 dayZenith = half3(0.015, 0.16, 0.72);
                half3 dayMid    = half3(0.06,  0.40, 0.92);
                half3 dayHoriz  = half3(0.36,  0.74, 0.98);

                half3 dayGrad = lerp(dayHoriz, dayMid, smoothstep(0.0, 0.22, up));
                dayGrad = lerp(dayGrad, dayZenith, smoothstep(0.16, 0.72, up));

                float sunAzimuth = saturate(dot(normalize(float3(dir.x, 0, dir.z) + 1e-5), normalize(float3(sunDir.x, 0, sunDir.z) + 1e-5)) * 0.5 + 0.5);
                half3 sunsetZenith = half3(0.016, 0.032, 0.105);
                half3 sunsetMid    = half3(0.045, 0.095, 0.22);
                half3 sunsetHoriz  = lerp(half3(0.12, 0.18, 0.30), half3(1.25, 0.42, 0.08), pow(sunAzimuth, 1.6));

                half3 sunsetGrad = lerp(sunsetMid, sunsetZenith, smoothstep(0.10, 0.55, up));
                sunsetGrad += sunsetHoriz * exp(-up * 7.5);

                half3 sky = dayGrad * dayFactor + sunsetGrad * sunsetFactor;

                float cosTheta = dot(dir, sunDir);
                float sunAngle = acos(saturate(cosTheta));
                float visMask = smoothstep(-0.08, 0.02, sunY) * smoothstep(-0.02, 0.02, dir.y);

                float aureole = exp(-sunAngle * 14.0) * 0.22 + exp(-sunAngle * 42.0) * 1.15;
                half3 sunTint = lerp(half3(1.0, 0.92, 0.76), half3(1.35, 0.48, 0.12), sunsetFactor);
                sky += sunTint * aureole * _SunAureoleStrength * visMask;

                float sunDisk = smoothstep(_SunDiskSize * 1.05, _SunDiskSize * 0.75, sunAngle);
                sky += sunTint * 10.0 * sunDisk * visMask;

                dayMaskOut = dayFactor;
                sunsetMaskOut = sunsetFactor;
                horizonColOut = lerp(dayHoriz * dayFactor, sunsetHoriz * sunsetFactor, sunsetFactor);
                return sky;
            }

            half3 evaluateVolumetricPainterlyClouds(
                float3 rawDir,
                float3 sunDir,
                float3 moonDir,
                float dayFactor,
                float sunsetFactor,
                float pureNight,
                half3 horizonScatterCol,
                float jitter,
                out half cloudAlphaOut)
            {
                cloudAlphaOut = 0.0h;
                if (rawDir.y <= -0.01) return 0.0h;

                const float earthRadius = 60000.0;
                const float cloudBottom = 2100.0;
                const float cloudTop = 5200.0;
                const float cloudThickness = cloudTop - cloudBottom;

                float3 ro = float3(0.0, earthRadius, 0.0);
                float2 hitBottom = raySphere(ro, rawDir, earthRadius + cloudBottom);
                float2 hitTop = raySphere(ro, rawDir, earthRadius + cloudTop);

                float tStart = max(0.0, hitBottom.y);
                float tEnd = min(hitTop.y, 17500.0);
                if (tEnd <= tStart) return 0.0h;

                half3 dayLit      = half3(1.42, 1.45, 1.50);
                half3 dayMid      = half3(0.76, 0.86, 0.99);
                half3 dayShadow   = half3(0.42, 0.53, 0.85);
                half3 dayBottom   = half3(0.33, 0.45, 0.79);

                half3 sunLit      = half3(2.15, 0.95, 0.35);
                half3 sunMid      = half3(0.92, 0.38, 0.42);
                half3 sunShadow   = half3(0.14, 0.13, 0.34);
                half3 sunBottom   = half3(0.58, 0.25, 0.32);

                half3 nightLit    = half3(0.38, 0.50, 0.82) * _MoonIntensity * 0.55;
                half3 nightMid    = half3(0.06, 0.08, 0.16);
                half3 nightShadow = half3(0.02, 0.025, 0.055);
                half3 nightBottom = half3(0.035, 0.045, 0.09);

                float wSum = max(0.0001, dayFactor + sunsetFactor + pureNight);
                half3 cLit    = (dayLit * dayFactor + sunLit * sunsetFactor + nightLit * pureNight) / wSum;
                half3 cMid    = (dayMid * dayFactor + sunMid * sunsetFactor + nightMid * pureNight) / wSum;
                half3 cShadow = (dayShadow * dayFactor + sunShadow * sunsetFactor + nightShadow * pureNight) / wSum;
                half3 cBottom = (dayBottom * dayFactor + sunBottom * sunsetFactor + nightBottom * pureNight) / wSum;

                float3 activeLightDir = normalize(lerp(sunDir, moonDir, pureNight));
                float cosTheta = dot(rawDir, activeLightDir);

                float g = 0.60;
                float g2 = g * g;
                float hg = (1.0 - g2) / (4.0 * 3.14159 * pow(max(0.001, 1.0 + g2 - 2.0 * g * cosTheta), 1.5));
                float silverPhase = saturate(hg * 1.35 + pow(saturate(cosTheta), 16.0) * 0.80);

                half3 silverTint = lerp(half3(1.35, 1.32, 1.25), half3(2.45, 1.08, 0.38), sunsetFactor);
                silverTint = lerp(silverTint, half3(0.55, 0.72, 1.15) * _MoonIntensity * 0.4, pureNight);

                float3 windOffset = float3(_Time.y * _CloudSpeed * 1800.0, _Time.y * _CloudMorphSpeed * 220.0, _Time.y * _CloudSpeed * 650.0);

                // Поиск грубых пересечений + привязка к изоповерхности с фиксированными подшагами (убирает кольца)
                const int COARSE_STEPS = 44;
                float coarseStep = (tEnd - tStart) / (float)COARSE_STEPS;
                float prevT = tStart;
                float prevField = -0.1;
                float t = tStart + coarseStep * 0.5;

                half3 accumColor = 0.0h;
                float transmittance = 1.0;

                [loop]
                for (int s = 0; s < COARSE_STEPS; s++)
                {
                    if (t >= tEnd || transmittance < 0.02) break;

                    float3 pos = ro + rawDir * t;
                    float alt = length(pos) - earthRadius;
                    float hFrac = saturate((alt - cloudBottom) / cloudThickness);

                    float3 wp;
                    float localH;
                    float field = sampleCloudSignedField(pos, hFrac, windOffset, wp, localH);

                    if (field > 0.0)
                    {
                        float tEntry = tStart;
                        if (s > 0)
                        {
                            float a = prevT;
                            float b = t;
                            float fa = prevField;
                            float fb = field;

                            [unroll]
                            for (int k = 0; k < 3; k++)
                            {
                                float mid = 0.5 * (a + b);
                                float3 mPos = ro + rawDir * mid;
                                float mH = saturate((length(mPos) - earthRadius - cloudBottom) / cloudThickness);
                                float3 mWp;
                                float mLocalH;
                                float fm = sampleCloudSignedField(mPos, mH, windOffset, mWp, mLocalH);
                                if (fm > 0.0) { b = mid; fb = fm; }
                                else          { a = mid; fa = fm; }
                            }
                            float frac0 = saturate(-fa / max(1e-5, fb - fa));
                            tEntry = lerp(a, b, frac0);
                        }

                        // Идём фиксированными гладкими шагами от найденной поверхности облака
                        float subT = tEntry;
                        float subDt = 55.0;

                        [unroll]
                        for (int sub = 0; sub < 5; sub++)
                        {
                            float sampleT = subT + subDt * 0.5;
                            if (sampleT >= tEnd || transmittance < 0.02) break;

                            float3 sPos = ro + rawDir * sampleT;
                            float sAlt = length(sPos) - earthRadius;
                            float sHFrac = saturate((sAlt - cloudBottom) / cloudThickness);

                            float3 sWp;
                            float sLocalH;
                            float sField = sampleCloudSignedField(sPos, sHFrac, windOffset, sWp, sLocalH);

                            if (sField > 0.0)
                            {
                                float dens = evaluateCloudDensity(sField, sWp, sLocalH);
                                if (dens > 0.001)
                                {
                                    float3 lPos = sPos + activeLightDir * 380.0;
                                    float hLight = saturate((length(lPos) - earthRadius - cloudBottom) / cloudThickness);
                                    float occ = (hLight < 1.0) ? sampleCloudShadow(lPos, hLight, windOffset) : 0.0;

                                    float directionalSlope = saturate(0.44 + (saturate(sField * 3.5) - occ) * 1.45);
                                    float opticalDepth = occ * _CloudDensity;

                                    float beer = exp(-opticalDepth * 2.0);
                                    float powder = 1.0 - exp(-opticalDepth * 3.0);
                                    float multipleScatter = beer + powder * 0.22 * saturate(cosTheta * 0.5 + 0.5);

                                    float litFactor = saturate(multipleScatter * 0.60 + directionalSlope * 0.50 + sHFrac * 0.32 - 0.06);

                                    half3 sampleCol = lerp(cShadow, cMid, smoothstep(0.18, 0.44, litFactor));
                                    sampleCol = lerp(sampleCol, cLit, smoothstep(0.42, 0.72, litFactor));
                                    sampleCol = lerp(cBottom, sampleCol, smoothstep(0.0, 0.24, sHFrac));

                                    float edgeThinness = exp(-opticalDepth * 1.5) * (1.0 - dens * 0.45);
                                    sampleCol += silverTint * silverPhase * edgeThinness * _CloudSilverLining;

                                    float stepAlpha = 1.0 - exp(-dens * subDt * 0.0095 * _CloudDensity);
                                    accumColor += transmittance * stepAlpha * sampleCol;
                                    transmittance *= (1.0 - stepAlpha);
                                }
                            }

                            subT += subDt;
                            subDt *= 1.30;
                        }

                        prevT = max(t, subT);
                        prevField = -0.05;
                        t = prevT + coarseStep * 0.5;
                    }
                    else
                    {
                        prevT = t;
                        prevField = field;
                        t += coarseStep;
                    }
                }

                half cumulusAlpha = saturate(1.0 - transmittance);
                half3 cumulusCol = (cumulusAlpha > 0.001h) ? (accumColor / cumulusAlpha) : 0.0h;

                half cirrusAlpha = 0.0h;
                half3 cirrusCol = 0.0h;
                if (cumulusAlpha < 0.96h && _CirrusIntensity > 0.001)
                {
                    float2 cUV = rawDir.xz / pow(max(rawDir.y + 0.14, 0.03), 0.82);
                    float2 wind2D = float2(_Time.y * _CloudSpeed * 0.4, _Time.y * _CloudSpeed * 0.15);
                    float3 cp = float3((cUV + wind2D) * (_CloudScale * 0.22), _Time.y * _CloudMorphSpeed * 0.15);
                    float warp = sampleNoiseTex(cp * 1.3).a * 0.35;
                    float cirrusNoise = sampleNoiseTex(float3(cp.x * 2.2 + warp, cp.y * 0.55 - warp * 0.5, cp.z)).r;
                    cirrusAlpha = saturate(smoothstep(0.56, 0.82, cirrusNoise) * _CirrusIntensity * (1.0 - cumulusAlpha * 0.85));

                    cirrusCol = lerp(half3(1.18, 1.24, 1.35), half3(1.60, 0.65, 0.28), sunsetFactor);
                    cirrusCol = lerp(cirrusCol, half3(0.12, 0.18, 0.34), pureNight);
                }

                half totalAlpha = saturate(cumulusAlpha + cirrusAlpha * 0.55h);
                half3 finalCloudCol = lerp(cirrusCol, cumulusCol, saturate(cumulusAlpha / max(0.001h, totalAlpha)));

                float horizonFade = smoothstep(-0.002, 0.075, rawDir.y);
                half3 atmosHorizon = lerp(horizonScatterCol, _HorizonColor.rgb, pureNight);
                finalCloudCol = lerp(atmosHorizon, finalCloudCol, smoothstep(0.0, 0.14, rawDir.y));

                cloudAlphaOut = totalAlpha * horizonFade;
                return finalCloudCol;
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
                float blueJitter = interleavedGradientNoise(IN.positionHCS.xy);

                float3 sunDir = normalize(float3(
                    cos(_SunPitch) * sin(_SunYaw),
                    sin(_SunPitch),
                    cos(_SunPitch) * cos(_SunYaw)
                ));

                float3 moonDir = normalize(float3(
                    cos(_MoonPitch) * sin(_MoonYaw),
                    sin(_MoonPitch),
                    cos(_MoonPitch) * cos(_MoonYaw)
                ));

                float dayMask = 0.0;
                float sunsetMask = 0.0;
                half3 horizonScatterCol = 0.0;
                half3 dayTwilightCol = evaluatePainterlySky(rawDir, sunDir, dayMask, sunsetMask, horizonScatterCol);

                float pureNight = 1.0 - smoothstep(-0.18, 0.02, sunDir.y);
                float zenithWindow = smoothstep(0.08, 0.45, rawDir.y);
                float nightVisibility = saturate(pureNight + sunsetMask * zenithWindow * 0.95);
                float atmosphereMask = smoothstep(-0.01, 0.18, rawDir.y);

                half3 skyCol = dayTwilightCol;

                if (nightVisibility > 0.001)
                {
                    float pixelFootprint = length(fwidth(rawDir));
                    float up = saturate(rawDir.y);
                    float horizonFactor = pow(1.0 - up, 3.8);
                    half3 nightSkyCol = lerp(_ZenithColor.rgb, _HorizonColor.rgb, horizonFactor);

                    float belowHorizonFade = smoothstep(-0.08, 0.015, rawDir.y);
                    float lowHorizonGlow = exp(-up * 26.0) * belowHorizonFade * _HorizonGlowIntensity;
                    nightSkyCol += _HorizonGlowColor.rgb * lowHorizonGlow;

                    float airglowBand = exp(-pow((rawDir.y - 0.14) * 12.0, 2.0));
                    nightSkyCol += half3(0.05, 0.14, 0.10) * airglowBand * _AirglowIntensity;

                    float3 skyDir = rotateAroundAxis(rawDir, float3(0.0, 0.78, 0.62), _Time.y * _RotationSpeed);

                    float c = cos(_MilkyWayTilt);
                    float s = sin(_MilkyWayTilt);
                    float3 mwDir = float3(skyDir.x * c - skyDir.y * s, skyDir.x * s + skyDir.y * c, skyDir.z);

                    float warp = (sampleNoiseTex(mwDir * 0.45).r - 0.5) * 0.38;
                    float band = exp(-abs(mwDir.x + warp) * 5.8);
                    float coreBand = exp(-abs(mwDir.x + warp) * 14.0);

                    float mwClouds = sampleNoiseTex(mwDir * 0.85 + float3(warp, 0.0, -warp)).r;
                    float dustLanes = sampleNoiseTex(mwDir * 1.9 + float3(0.42, 0.18, 0.91)).a;

                    float dustMask = smoothstep(0.38, 0.66, dustLanes) * coreBand;
                    float mwShape = band * smoothstep(0.26, 0.80, mwClouds) * (1.0 - dustMask * 0.88);

                    half3 mwColor = lerp(_MilkyWayColor.rgb, _MilkyWayCoreColor.rgb, coreBand * smoothstep(0.32, 0.72, mwClouds));
                    nightSkyCol += mwColor * mwShape * _MilkyWayIntensity * atmosphereMask;

                    float d = _StarDensity;
                    half3 stars = 0;
                    stars += starLayer(skyDir, 240.0, lerp(0.96, 0.82, d), horizonFactor, pixelFootprint, 3.0) * 0.35;
                    stars += starLayer(skyDir, 120.0, lerp(0.97, 0.86, d), horizonFactor, pixelFootprint, 3.5) * 0.85;
                    stars += starLayer(skyDir, 48.0,  lerp(0.985, 0.92, d), horizonFactor, pixelFootprint, 2.5) * 1.65;
                    stars += starLayer(skyDir, 310.0, 0.64, horizonFactor, pixelFootprint, 2.2) * mwShape * 1.85;

                    nightSkyCol += stars * _StarBrightness * atmosphereMask;
                    skyCol += nightSkyCol * nightVisibility;
                }

                float moonCos = dot(rawDir, moonDir);
                if (moonCos > 0.5 && _MoonIntensity > 0.001)
                {
                    float moonHalo = pow(saturate(moonCos), 48.0) * 0.16 + pow(saturate(moonCos), 280.0) * 0.32;
                    skyCol += half3(0.55, 0.68, 0.90) * moonHalo * _MoonIntensity * atmosphereMask * lerp(0.08, 1.0, pureNight);

                    float3 moonRight = normalize(cross(float3(0, 1, 0), moonDir));
                    float3 moonUp = cross(moonDir, moonRight);
                    float2 moonUV = float2(dot(rawDir - moonDir, moonRight), dot(rawDir - moonDir, moonUp)) / _MoonSize;
                    float r2 = dot(moonUV, moonUV);

                    if (r2 < 1.0)
                    {
                        float z = sqrt(max(0.0, 1.0 - r2));
                        float3 moonNormal = float3(moonUV.x, moonUV.y, z);

                        float3 phaseLight;
                        if (_AutoMoonPhase > 0.5)
                        {
                            phaseLight = normalize(float3(
                                dot(sunDir, moonRight),
                                dot(sunDir, moonUp),
                                dot(sunDir, -moonDir)
                            ));
                        }
                        else
                        {
                            phaseLight = normalize(float3(_MoonPhase, 0.2, 1.0 - abs(_MoonPhase)));
                        }

                        float ndotl = smoothstep(-0.06, 0.20, dot(moonNormal, phaseLight));
                        float craters = sampleNoiseTex(moonNormal * 1.1).r * 0.35 + 0.75;
                        float limb = smoothstep(1.0, 0.92, sqrt(r2));

                        float earthshine = 0.045 * pureNight;
                        half3 moonSurface = half3(0.86, 0.91, 1.0) * craters * (earthshine + ndotl * _MoonIntensity);
                        float moonBlend = limb * atmosphereMask * saturate(ndotl + pureNight * 0.85);
                        skyCol = lerp(skyCol, skyCol * (1.0 - 0.75 * pureNight) + moonSurface, moonBlend);
                    }
                }

                half cloudAlpha = 0.0h;
                half3 cloudCol = evaluateVolumetricPainterlyClouds(
                    rawDir,
                    sunDir,
                    moonDir,
                    dayMask,
                    sunsetMask,
                    pureNight,
                    horizonScatterCol,
                    blueJitter,
                    cloudAlpha
                );
                skyCol = lerp(skyCol, cloudCol, cloudAlpha);

                half3 belowHorizonCol = lerp(_ZenithColor.rgb * 0.35, horizonScatterCol + _HorizonColor.rgb * pureNight * 0.6, 0.85);
                skyCol = lerp(belowHorizonCol, skyCol, smoothstep(-0.085, 0.005, rawDir.y));

                skyCol *= _Exposure;
                if (_ApplyInternalACES > 0.5)
                {
                    skyCol = acesFilmic(skyCol);
                }
                skyCol += (blueJitter - 0.5) / 255.0;

                return half4(skyCol, 1.0);
            }
            ENDHLSL
        }
    }
}