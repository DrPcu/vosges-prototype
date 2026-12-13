#ifndef ANIME_CLOUDS_COMMON_INCLUDED
#define ANIME_CLOUDS_COMMON_INCLUDED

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
            lerp(hash31(i + float3(0, 0, 0)), hash31(i + float3(1, 0, 0)), f.x),
            lerp(hash31(i + float3(0, 1, 0)), hash31(i + float3(1, 1, 0)), f.x),
            f.y
        ),
        lerp(
            lerp(hash31(i + float3(0, 0, 1)), hash31(i + float3(1, 0, 1)), f.x),
            lerp(hash31(i + float3(0, 1, 1)), hash31(i + float3(1, 1, 1)), f.x),
            f.y
        ),
        f.z
    );
}

float3 noise3D_vec(float3 x)
{
    float3 i = floor(x);
    float3 f = frac(x);
    f = f * f * (3.0 - 2.0 * f);

    return lerp(
        lerp(
            lerp(hash33(i + float3(0, 0, 0)), hash33(i + float3(1, 0, 0)), f.x),
            lerp(hash33(i + float3(0, 1, 0)), hash33(i + float3(1, 1, 0)), f.x),
            f.y
        ),
        lerp(
            lerp(hash33(i + float3(0, 0, 1)), hash33(i + float3(1, 0, 1)), f.x),
            lerp(hash33(i + float3(0, 1, 1)), hash33(i + float3(1, 1, 1)), f.x),
            f.y
        ),
        f.z
    );
}

float fbm2(float3 p)
{
    float v = 0.5 * noise3D(p);
    p = p * 2.05 + float3(9.2, 4.1, 11.7);
    v += 0.25 * noise3D(p);
    return v * 1.333333;
}

float fbm3(float3 p)
{
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 3; i++)
    {
        v += a * noise3D(p);
        p = p * 2.05 + float3(9.2, 4.1, 11.7);
        a *= 0.5;
    }
    return v;
}

float worley3D(float3 p)
{
    float3 c = floor(p + 0.5);
    float minDist = 8.0;

    [unroll]
    for (int k = -1; k <= 0; k++)
    {
        [unroll]
        for (int j = -1; j <= 0; j++)
        {
            [unroll]
            for (int i = -1; i <= 0; i++)
            {
                float3 cell = c + float3(i, j, k);
                float3 o = cell + 0.25 + 0.50 * hash33(cell);
                float3 r = o - p;
                minDist = min(minDist, dot(r, r));
            }
        }
    }
    return 1.0 - saturate(sqrt(minDist) * 1.15);
}

float worleyFbm(float3 p)
{
    float w1 = worley3D(p);
    float w2 = worley3D(p * 2.13 + float3(3.7, 1.9, 5.2));
    return w1 * 0.68 + w2 * 0.32;
}

float2 raySphere(float3 ro, float3 rd, float rad)
{
    float b = dot(ro, rd);
    float c = dot(ro, ro) - rad * rad;
    float h = b * b - c;
    if (h < 0.0)
        return float2(-1.0, -1.0);
    h = sqrt(h);
    return float2(-b - h, -b + h);
}

float sampleCloudFieldWithWind(float3 worldPos, float heightFrac, float3 windOffset, out float3 outWp, out float outLocalH)
{
    outWp = 0.0;
    outLocalH = 0.0;

    float3 p = (worldPos + windOffset) * (0.00072 * _CloudScale);

    float3 shearedP = float3(p.x * 0.74 + p.z * 0.46, p.y * 1.05, p.z * 0.74 - p.x * 0.46);
    float3 macroWarp = noise3D_vec(shearedP * 0.28) - 0.5;
    float3 mp = shearedP + macroWarp * 1.35;

    float weatherMap = noise3D(mp * 0.24) * 0.65 + noise3D(mp * 0.55 + float3(4.2, 1.5, 8.3)) * 0.35;
    float coverageThreshold = lerp(0.75, 0.22, _CloudCoverage);
    float macroMask = smoothstep(coverageThreshold - 0.12, coverageThreshold + 0.14, weatherMap);
    if (macroMask <= 0.001)
        return -0.16;

    float towerHeight = lerp(0.32, 1.0, saturate(weatherMap * 1.45 - 0.18));
    float localH = heightFrac / max(0.28, towerHeight);
    if (localH > 1.0)
        return -0.16;

    float bottomFlat = smoothstep(0.0, 0.12, localH);
    float topRound = smoothstep(1.0, 0.24, localH);
    float heightProfile = bottomFlat * topRound;

    float maxPossible = heightProfile * macroMask;
    if (maxPossible <= 0.165)
        return maxPossible - 0.165;

    float3 detailWarp = noise3D_vec(p * 0.95) - 0.5;
    float3 wp = p + macroWarp * 0.85 + detailWarp * 0.45;

    float bodyFbm = fbm3(wp * 0.88);
    float billows = worley3D(wp * 1.65 + float3(0.0, -localH * 0.5, 0.0));
    float billowWeight = lerp(0.28, 0.58, localH);

    float structure = lerp(bodyFbm, billows, billowWeight) * maxPossible;

    outWp = wp;
    outLocalH = localH;
    return structure - 0.16;
}

float sampleCloudField(float3 worldPos, float heightFrac, out float3 outWp, out float outLocalH)
{
    float3 windOffset = float3(_Time.y * _CloudSpeed * 1800.0, _Time.y * _CloudMorphSpeed * 220.0, _Time.y * _CloudSpeed * 650.0);
    return sampleCloudFieldWithWind(worldPos, heightFrac, windOffset, outWp, outLocalH);
}

// Облегчённая выборка макроформы для маски перекрытия метеоров (без detailWarp и worley)
float sampleCloudFieldFast(float3 worldPos, float heightFrac, float3 windOffset)
{
    float3 p = (worldPos + windOffset) * (0.00072 * _CloudScale);

    float3 shearedP = float3(p.x * 0.74 + p.z * 0.46, p.y * 1.05, p.z * 0.74 - p.x * 0.46);
    float3 macroWarp = noise3D_vec(shearedP * 0.28) - 0.5;
    float3 mp = shearedP + macroWarp * 1.35;

    float weatherMap = noise3D(mp * 0.24) * 0.65 + noise3D(mp * 0.55 + float3(4.2, 1.5, 8.3)) * 0.35;
    float coverageThreshold = lerp(0.75, 0.22, _CloudCoverage);
    float macroMask = smoothstep(coverageThreshold - 0.12, coverageThreshold + 0.14, weatherMap);
    if (macroMask <= 0.001)
        return 0.0;

    float towerHeight = lerp(0.32, 1.0, saturate(weatherMap * 1.45 - 0.18));
    float localH = heightFrac / max(0.28, towerHeight);
    if (localH > 1.0)
        return 0.0;

    float heightProfile = smoothstep(0.0, 0.12, localH) * smoothstep(1.0, 0.24, localH);
    float maxPossible = heightProfile * macroMask;
    if (maxPossible <= 0.165)
        return 0.0;

    float3 wp = p + macroWarp * 0.85;
    float structure = fbm2(wp * 0.88) * maxPossible;
    float crispWidth = max(0.04, _CloudEdgeSharpness * 0.65);
    return smoothstep(0.0, crispWidth, max(0.0, structure - 0.16));
}

float evaluateCloudDensity(float signedField, float3 wp, float localH)
{
    float fineBillows = worley3D(wp * 3.4 + float3(1.7, -2.3, 4.1));
    float crispWisps = noise3D(wp * 6.8);
    float erosion = lerp(1.0 - crispWisps, 1.0 - fineBillows, 0.35 + localH * 0.55);

    float sculpted = max(0.0, signedField - erosion * 0.065 * (1.0 - saturate(signedField * 3.2)));
    float crispWidth = max(0.04, _CloudEdgeSharpness * 0.65);
    return smoothstep(0.0, crispWidth, sculpted);
}

// 3D-нормаль поверхности облака по градиенту поля
float3 estimateCloudNormalWithWind(float3 pos, float hFrac, float centerField, float3 windOffset)
{
    const float eps = 75.0;
    const float invThickness = 1.0 / 3100.0;
    float3 dummyWp;
    float dummyH;

    float dx = sampleCloudFieldWithWind(pos + float3(eps, 0.0, 0.0), hFrac, windOffset, dummyWp, dummyH);
    float dy = sampleCloudFieldWithWind(pos + float3(0.0, eps, 0.0), saturate(hFrac + eps * invThickness), windOffset, dummyWp, dummyH);
    float dz = sampleCloudFieldWithWind(pos + float3(0.0, 0.0, eps), hFrac, windOffset, dummyWp, dummyH);

    float3 grad = float3(centerField - dx, centerField - dy, centerField - dz);
    float len = length(grad);
    return (len > 1e-5) ? (grad / len) : float3(0.0, 1.0, 0.0);
}

float3 estimateCloudNormal(float3 pos, float hFrac, float centerField)
{
    float3 windOffset = float3(_Time.y * _CloudSpeed * 1800.0, _Time.y * _CloudMorphSpeed * 220.0, _Time.y * _CloudSpeed * 650.0);
    return estimateCloudNormalWithWind(pos, hFrac, centerField, windOffset);
}

float sampleCloudShadowWithWind(float3 worldPos, float heightFrac, float3 windOffset)
{
    float3 p = (worldPos + windOffset) * (0.00072 * _CloudScale);

    float3 shearedP = float3(p.x * 0.74 + p.z * 0.46, p.y * 1.05, p.z * 0.74 - p.x * 0.46);
    float3 macroWarp = noise3D_vec(shearedP * 0.28) - 0.5;
    float3 mp = shearedP + macroWarp * 1.35;

    float weatherMap = noise3D(mp * 0.24) * 0.65 + noise3D(mp * 0.55 + float3(4.2, 1.5, 8.3)) * 0.35;
    float coverageThreshold = lerp(0.75, 0.22, _CloudCoverage);
    float macroMask = smoothstep(coverageThreshold - 0.12, coverageThreshold + 0.14, weatherMap);
    if (macroMask <= 0.001)
        return 0.0;

    float towerHeight = lerp(0.32, 1.0, saturate(weatherMap * 1.45 - 0.18));
    float localH = heightFrac / max(0.28, towerHeight);
    if (localH > 1.0)
        return 0.0;

    float heightProfile = smoothstep(0.0, 0.12, localH) * smoothstep(1.0, 0.24, localH);
    float maxPossible = heightProfile * macroMask;
    if (maxPossible <= 0.165)
        return 0.0;

    float3 wp = p + macroWarp * 0.85;

    float bodyFbm = fbm2(wp * 0.88);
    float billows = worley3D(wp * 1.65 + float3(0.0, -localH * 0.5, 0.0));
    float structure = lerp(bodyFbm, billows, lerp(0.28, 0.58, localH)) * maxPossible;
    return saturate((structure - 0.16) * 4.5);
}

float sampleCloudShadow(float3 worldPos, float heightFrac)
{
    float3 windOffset = float3(_Time.y * _CloudSpeed * 1800.0, _Time.y * _CloudMorphSpeed * 220.0, _Time.y * _CloudSpeed * 650.0);
    return sampleCloudShadowWithWind(worldPos, heightFrac, windOffset);
}

// Полный расчёт цвета и прозрачности облаков для скайбокса
half3 evaluateVolumetricPainterlyClouds(
    float3 rawDir,
    float3 sunDir,
    float3 moonDir,
    float dayFactor,
    float sunsetFactor,
    float pureNight,
    half3 horizonScatterCol,
    out half cloudAlphaOut)
{
    cloudAlphaOut = 0.0h;
    if (rawDir.y <= -0.01)
        return 0.0h;

    const float earthRadius = 60000.0;
    const float cloudBottom = 2100.0;
    const float cloudTop = 5200.0;
    const float cloudThickness = cloudTop - cloudBottom;

    float3 ro = float3(0.0, earthRadius, 0.0);
    float2 hitBottom = raySphere(ro, rawDir, earthRadius + cloudBottom);
    float2 hitTop = raySphere(ro, rawDir, earthRadius + cloudTop);

    float tStart = max(0.0, hitBottom.y);
    float tEnd = min(hitTop.y, 17500.0);
    if (tEnd <= tStart)
        return 0.0h;

    half3 dayLit = half3(1.42, 1.45, 1.50);
    half3 dayMid = half3(0.76, 0.86, 0.99);
    half3 dayShadow = half3(0.42, 0.53, 0.85);
    half3 dayBottom = half3(0.33, 0.45, 0.79);

    half3 sunLit = half3(2.15, 0.95, 0.35);
    half3 sunMid = half3(0.92, 0.38, 0.42);
    half3 sunShadow = half3(0.14, 0.13, 0.34);
    half3 sunBottom = half3(0.58, 0.25, 0.32);

    half3 nightLit = half3(0.38, 0.50, 0.82) * _MoonIntensity * 0.55;
    half3 nightMid = half3(0.06, 0.08, 0.16);
    half3 nightShadow = half3(0.02, 0.025, 0.055);
    half3 nightBottom = half3(0.035, 0.045, 0.09);

    float wSum = max(0.0001, dayFactor + sunsetFactor + pureNight);
    half3 cLit = (dayLit * dayFactor + sunLit * sunsetFactor + nightLit * pureNight) / wSum;
    half3 cMid = (dayMid * dayFactor + sunMid * sunsetFactor + nightMid * pureNight) / wSum;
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

    const int COARSE_STEPS = 14;
    float coarseStep = (tEnd - tStart) / (float) COARSE_STEPS;
    float prevT = tStart;
    float t = tStart + coarseStep * 0.5;

    half3 accumColor = 0.0h;
    float transmittance = 1.0;

    [loop]
    for (int s = 0; s < COARSE_STEPS; s++)
    {
        if (t >= tEnd || transmittance < 0.025)
            break;

        float3 pos = ro + rawDir * t;
        float alt = length(pos) - earthRadius;
        float hFrac = saturate((alt - cloudBottom) / cloudThickness);

        float3 wp;
        float localH;
        float field = sampleCloudFieldWithWind(pos, hFrac, windOffset, wp, localH);

        if (field > 0.0)
        {
            float a = prevT;
            float b = t;
            if (s > 0)
            {
                [unroll]
                for (int k = 0; k < 2; k++)
                {
                    float mid = 0.5 * (a + b);
                    float3 mPos = ro + rawDir * mid;
                    float mH = saturate((length(mPos) - earthRadius - cloudBottom) / cloudThickness);
                    float3 mWp;
                    float mLocalH;
                    if (sampleCloudFieldWithWind(mPos, mH, windOffset, mWp, mLocalH) > 0.0)
                        b = mid;
                    else
                        a = mid;
                }
            }
            else
            {
                b = tStart;
            }

            float subT = b;
            float subDt = 65.0;
            float3 cachedNormal = float3(0.0, 1.0, 0.0);
            bool hasNormal = false;

            [unroll]
            for (int sub = 0; sub < 4; sub++)
            {
                float sampleT = subT + subDt * 0.5;
                if (sampleT >= tEnd || transmittance < 0.025)
                    break;

                float3 sPos = ro + rawDir * sampleT;
                float sAlt = length(sPos) - earthRadius;
                float sHFrac = saturate((sAlt - cloudBottom) / cloudThickness);

                float3 sWp;
                float sLocalH;
                float sField = sampleCloudFieldWithWind(sPos, sHFrac, windOffset, sWp, sLocalH);

                if (sField > 0.0)
                {
                    float dens = evaluateCloudDensity(sField, sWp, sLocalH);
                    if (dens > 0.001)
                    {
                        // Вычисляем нормаль только один раз на поверхности при входе в облако
                        if (!hasNormal)
                        {
                            cachedNormal = estimateCloudNormalWithWind(sPos, sHFrac, sField, windOffset);
                            hasNormal = true;
                        }

                        float wrapLight = saturate(dot(cachedNormal, activeLightDir) * 0.52 + 0.48);

                        float3 lPos = sPos + activeLightDir * 420.0;
                        float hLight = saturate((length(lPos) - earthRadius - cloudBottom) / cloudThickness);
                        float occ = (hLight < 1.0) ? sampleCloudShadowWithWind(lPos, hLight, windOffset) : 0.0;
                        float shadowTerm = exp(-occ * _CloudDensity * 1.65);

                        float litFactor = saturate(wrapLight * 0.62 * (0.35 + 0.65 * shadowTerm) + sHFrac * 0.34 + shadowTerm * 0.18 - 0.06);

                        half3 sampleCol = lerp(cShadow, cMid, smoothstep(0.16, 0.46, litFactor));
                        sampleCol = lerp(sampleCol, cLit, smoothstep(0.44, 0.78, litFactor));
                        sampleCol = lerp(cBottom, sampleCol, smoothstep(0.0, 0.24, sHFrac));

                        float edgeThinness = shadowTerm * (1.0 - dens * 0.5);
                        sampleCol += silverTint * silverPhase * edgeThinness * _CloudSilverLining;

                        float stepAlpha = 1.0 - exp(-dens * subDt * 0.0085 * _CloudDensity);
                        accumColor += transmittance * stepAlpha * sampleCol;
                        transmittance *= (1.0 - stepAlpha);
                    }
                }

                subT += subDt;
                subDt *= 1.32;
            }

            prevT = max(t, subT);
            t = prevT + coarseStep * 0.65;
        }
        else
        {
            prevT = t;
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
        float3 cp = float3((cUV + wind2D) * (_CloudScale * 0.65), _Time.y * _CloudMorphSpeed * 0.4);
        float warp = fbm2(cp * 1.3) * 0.9;
        float cirrusNoise = fbm2(float3(cp.x * 2.2 + warp, cp.y * 0.55 - warp * 0.5, cp.z));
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

// Ускоренный 12-шаговый расчёт непрозрачности облаков для перекрытия метеоров
half evaluateCloudOcclusionAlpha(float3 rawDir)
{
    if (rawDir.y <= -0.01)
        return 0.0h;

    const float earthRadius = 60000.0;
    const float cloudBottom = 2100.0;
    const float cloudTop = 5200.0;
    const float cloudThickness = cloudTop - cloudBottom;

    float3 ro = float3(0.0, earthRadius, 0.0);
    float2 hitBottom = raySphere(ro, rawDir, earthRadius + cloudBottom);
    float2 hitTop = raySphere(ro, rawDir, earthRadius + cloudTop);

    float tStart = max(0.0, hitBottom.y);
    float tEnd = min(hitTop.y, 17500.0);
    if (tEnd <= tStart)
        return 0.0h;

    float3 windOffset = float3(_Time.y * _CloudSpeed * 1800.0, _Time.y * _CloudMorphSpeed * 220.0, _Time.y * _CloudSpeed * 650.0);

    const int OCCLUSION_STEPS = 12;
    float stepSize = (tEnd - tStart) / (float) OCCLUSION_STEPS;
    float t = tStart + stepSize * 0.5;
    float transmittance = 1.0;

    [loop]
    for (int s = 0; s < OCCLUSION_STEPS; s++)
    {
        if (t >= tEnd || transmittance < 0.03)
            break;

        float3 pos = ro + rawDir * t;
        float alt = length(pos) - earthRadius;
        float hFrac = saturate((alt - cloudBottom) / cloudThickness);

        float dens = sampleCloudFieldFast(pos, hFrac, windOffset);
        if (dens > 0.001)
        {
            float stepAlpha = 1.0 - exp(-dens * stepSize * 0.0085 * _CloudDensity);
            transmittance *= (1.0 - stepAlpha);
        }

        t += stepSize;
    }

    half cumulusAlpha = saturate(1.0 - transmittance);

    half cirrusAlpha = 0.0h;
    if (cumulusAlpha < 0.96h && _CirrusIntensity > 0.001)
    {
        float2 cUV = rawDir.xz / pow(max(rawDir.y + 0.14, 0.03), 0.82);
        float2 wind2D = float2(_Time.y * _CloudSpeed * 0.4, _Time.y * _CloudSpeed * 0.15);
        float3 cp = float3((cUV + wind2D) * (_CloudScale * 0.65), _Time.y * _CloudMorphSpeed * 0.4);
        float warp = fbm2(cp * 1.3) * 0.9;
        float cirrusNoise = fbm2(float3(cp.x * 2.2 + warp, cp.y * 0.55 - warp * 0.5, cp.z));
        cirrusAlpha = saturate(smoothstep(0.56, 0.82, cirrusNoise) * _CirrusIntensity * (1.0 - cumulusAlpha * 0.85));
    }

    half totalAlpha = saturate(cumulusAlpha + cirrusAlpha * 0.55h);
    float horizonFade = smoothstep(-0.002, 0.075, rawDir.y);
    return totalAlpha * horizonFade;
}

#endif