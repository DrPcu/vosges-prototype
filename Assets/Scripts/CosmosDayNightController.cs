using UnityEngine;
using UnityEngine.Rendering;

[ExecuteAlways]
public class CosmosDayNightController : MonoBehaviour
{
    [Header("Skybox & Meteors")]
    public Material skyboxMaterial;
    [Tooltip("Материал метеоров с шейдером Custom/MeteorCloudOccluded для синхронизации облачной маски")]
    public Material meteorMaterial;

    [Header("Scene Lights")]
    public Light sunLight;
    public Light moonLight;
    [Range(0f, 8f)] public float sunMaxIntensity = 2.2f;
    [Range(0f, 3f)] public float moonMaxIntensity = 0.45f;

    [Header("Time & Astronomy")]
    [Range(0f, 24f)] public float timeOfDay = 10.5f;
    public bool autoAdvanceTime = true;
    [Tooltip("Игровых часов в реальную минуту")]
    public float timeSpeed = 0.25f;
    [Range(-60f, 60f)] public float latitude = 45f;
    [Range(-23.44f, 23.44f)] public float seasonDeclination = 12f;

    [Header("Moon Orbit")]
    [Range(0f, 24f)] public float moonPhaseOffsetHours = 11.2f;

    [Header("Clouds")]
    [Range(0f, 0.15f)] public float cloudSpeed = 0.012f;
    [Range(0f, 0.1f)] public float cloudMorphSpeed = 0.006f;

    [Header("Environment & Fog Sync")]
    public bool syncAmbientAndFog = true;

    private static readonly int SunPitchID = Shader.PropertyToID("_SunPitch");
    private static readonly int SunYawID = Shader.PropertyToID("_SunYaw");
    private static readonly int MoonPitchID = Shader.PropertyToID("_MoonPitch");
    private static readonly int MoonYawID = Shader.PropertyToID("_MoonYaw");
    private static readonly int CloudSpeedID = Shader.PropertyToID("_CloudSpeed");
    private static readonly int CloudMorphSpeedID = Shader.PropertyToID("_CloudMorphSpeed");

    private static readonly int CloudCoverageID = Shader.PropertyToID("_CloudCoverage");
    private static readonly int CloudDensityID = Shader.PropertyToID("_CloudDensity");
    private static readonly int CloudScaleID = Shader.PropertyToID("_CloudScale");
    private static readonly int CloudEdgeSharpnessID = Shader.PropertyToID("_CloudEdgeSharpness");
    private static readonly int CirrusIntensityID = Shader.PropertyToID("_CirrusIntensity");

    private void Update()
    {
        if (Application.isPlaying && autoAdvanceTime)
        {
            timeOfDay = (timeOfDay + (Time.deltaTime / 60f) * timeSpeed) % 24f;
        }

        UpdateAtmosphereAndLights();
    }

    private void UpdateAtmosphereAndLights()
    {
        CalculateSphericalCoords(timeOfDay, latitude, seasonDeclination, out float sunPitch, out float sunYaw);

        float moonTime = (timeOfDay + moonPhaseOffsetHours) % 24f;
        float moonDeclination = Mathf.Clamp(seasonDeclination + Mathf.Sin(moonTime * 0.26f) * 5.14f, -28f, 28f);
        CalculateSphericalCoords(moonTime, latitude, moonDeclination, out float moonPitch, out float moonYaw);

        if (skyboxMaterial != null)
        {
            skyboxMaterial.SetFloat(SunPitchID, sunPitch);
            skyboxMaterial.SetFloat(SunYawID, sunYaw);
            skyboxMaterial.SetFloat(MoonPitchID, moonPitch);
            skyboxMaterial.SetFloat(MoonYawID, moonYaw);
            skyboxMaterial.SetFloat(CloudSpeedID, cloudSpeed);
            skyboxMaterial.SetFloat(CloudMorphSpeedID, cloudMorphSpeed);

            if (meteorMaterial != null)
            {
                SyncCloudParamsToMeteor();
            }
        }

        Vector3 sunDir = SphericalToDirection(sunPitch, sunYaw);
        Vector3 moonDir = SphericalToDirection(moonPitch, moonYaw);

        float sunY = sunDir.y;
        float dayFactor = SmoothStep01(-0.02f, 0.24f, sunY);
        float sunsetFactor = Mathf.Exp(-Mathf.Pow((sunY - 0.01f) * 9.0f, 2.0f));
        float nightFactor = 1.0f - SmoothStep01(-0.18f, 0.02f, sunY);

        UpdateDirectionalLights(sunDir, moonDir, dayFactor, sunsetFactor, nightFactor);

        if (syncAmbientAndFog)
        {
            UpdateEnvironmentLighting(dayFactor, sunsetFactor, nightFactor);
        }
    }

    private void SyncCloudParamsToMeteor()
    {
        meteorMaterial.SetFloat(CloudCoverageID, skyboxMaterial.GetFloat(CloudCoverageID));
        meteorMaterial.SetFloat(CloudDensityID, skyboxMaterial.GetFloat(CloudDensityID));
        meteorMaterial.SetFloat(CloudScaleID, skyboxMaterial.GetFloat(CloudScaleID));
        meteorMaterial.SetFloat(CloudEdgeSharpnessID, skyboxMaterial.GetFloat(CloudEdgeSharpnessID));
        meteorMaterial.SetFloat(CloudSpeedID, cloudSpeed);
        meteorMaterial.SetFloat(CloudMorphSpeedID, cloudMorphSpeed);
        meteorMaterial.SetFloat(CirrusIntensityID, skyboxMaterial.GetFloat(CirrusIntensityID));
    }

    private void UpdateDirectionalLights(Vector3 sunDir, Vector3 moonDir, float dayFactor, float sunsetFactor, float nightFactor)
    {
        bool sunActive = sunDir.y > -0.05f;

        if (sunLight != null)
        {
            sunLight.enabled = sunActive;
            if (sunActive)
            {
                sunLight.transform.rotation = Quaternion.LookRotation(-sunDir, Vector3.up);

                float horizonFade = SmoothStep01(-0.05f, 0.08f, sunDir.y);
                sunLight.intensity = sunMaxIntensity * horizonFade;

                Color noonColor = new Color(1.0f, 0.96f, 0.88f);
                Color sunsetColor = new Color(1.0f, 0.48f, 0.18f);
                sunLight.color = Color.Lerp(sunsetColor, noonColor, SmoothStep01(0.0f, 0.25f, sunDir.y));

                RenderSettings.sun = sunLight;
            }
        }

        if (moonLight != null)
        {
            bool moonActive = !sunActive && moonDir.y > -0.03f;
            moonLight.enabled = moonActive;

            if (moonActive)
            {
                moonLight.transform.rotation = Quaternion.LookRotation(-moonDir, Vector3.up);

                float moonHorizonFade = SmoothStep01(-0.03f, 0.08f, moonDir.y);
                moonLight.intensity = moonMaxIntensity * nightFactor * moonHorizonFade;
                moonLight.color = new Color(0.56f, 0.70f, 0.98f);

                RenderSettings.sun = moonLight;
            }
        }
    }

    private void UpdateEnvironmentLighting(float dayFactor, float sunsetFactor, float nightFactor)
    {
        RenderSettings.ambientMode = AmbientMode.Trilight;

        Color daySky = new Color(0.18f, 0.42f, 0.85f);
        Color dayEquator = new Color(0.38f, 0.62f, 0.92f);
        Color dayGround = new Color(0.14f, 0.22f, 0.36f);

        Color sunsetSky = new Color(0.14f, 0.18f, 0.38f);
        Color sunsetEquator = new Color(0.75f, 0.36f, 0.22f);
        Color sunsetGround = new Color(0.18f, 0.12f, 0.24f);

        Color nightSky = new Color(0.05f, 0.07f, 0.16f);
        Color nightEquator = new Color(0.09f, 0.11f, 0.22f);
        Color nightGround = new Color(0.03f, 0.04f, 0.08f);

        float totalWeight = Mathf.Max(0.0001f, dayFactor + sunsetFactor + nightFactor);

        Color sky = (daySky * dayFactor + sunsetSky * sunsetFactor + nightSky * nightFactor) / totalWeight;
        Color equator = (dayEquator * dayFactor + sunsetEquator * sunsetFactor + nightEquator * nightFactor) / totalWeight;
        Color ground = (dayGround * dayFactor + sunsetGround * sunsetFactor + nightGround * nightFactor) / totalWeight;

        RenderSettings.ambientSkyColor = sky;
        RenderSettings.ambientEquatorColor = equator;
        RenderSettings.ambientGroundColor = ground;

        if (RenderSettings.fog)
        {
            RenderSettings.fogColor = equator;
        }
    }

    private static Vector3 SphericalToDirection(float pitch, float yaw)
    {
        return new Vector3(
            Mathf.Cos(pitch) * Mathf.Sin(yaw),
            Mathf.Sin(pitch),
            Mathf.Cos(pitch) * Mathf.Cos(yaw)
        ).normalized;
    }

    private static void CalculateSphericalCoords(float hour, float latDeg, float declDeg, out float pitch, out float yaw)
    {
        float hourAngle = (hour - 12f) * 15f * Mathf.Deg2Rad;
        float lat = latDeg * Mathf.Deg2Rad;
        float decl = declDeg * Mathf.Deg2Rad;

        float sinAlt = Mathf.Sin(lat) * Mathf.Sin(decl) + Mathf.Cos(lat) * Mathf.Cos(decl) * Mathf.Cos(hourAngle);
        pitch = Mathf.Asin(Mathf.Clamp(sinAlt, -1f, 1f));

        float cosAz = (Mathf.Sin(decl) - Mathf.Sin(lat) * sinAlt) / Mathf.Max(0.001f, Mathf.Cos(lat) * Mathf.Cos(pitch));
        yaw = Mathf.Acos(Mathf.Clamp(cosAz, -1f, 1f));
        if (Mathf.Sin(hourAngle) > 0f) yaw = -yaw;
    }

    private static float SmoothStep01(float edge0, float edge1, float x)
    {
        float t = Mathf.Clamp01((x - edge0) / (edge1 - edge0));
        return t * t * (3f - 2f * t);
    }
}