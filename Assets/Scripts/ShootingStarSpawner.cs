using UnityEngine;

[RequireComponent(typeof(ParticleSystem))]
public class ShootingStarSpawner : MonoBehaviour
{
    [Header("Normal Night Timing")]
    public float minDelay = 15f;
    public float maxDelay = 45f;

    [Header("Meteor Shower (Звездопад)")]
    [Range(0f, 1f)] public float showerChance = 0.04f;
    public float showerDuration = 20f;
    public float showerInterval = 0.85f;

    [Header("Sky Dome & Trajectory")]
    public float skyRadius = 120f;
    [Range(0.12f, 0.4f)] public float minEndElevation = 0.18f;
    [Range(0.35f, 0.75f)] public float maxEndElevation = 0.52f;
    [Range(5f, 45f)] public float minDiveAngle = 10f;
    [Range(15f, 60f)] public float maxDiveAngle = 32f;

    [Header("Meteor Settings")]
    public float speed = 155f;
    public float lifetime = 0.65f;
    public float headScale = 1.3f;
    [Range(0f, 1f)] public float bolideChance = 0.15f;

#if UNITY_EDITOR
    [Header("Debug (Только в редакторе)")]
    public bool enableDebugHotkeys = true;
    public float holdSpamInterval = 0.05f;
    public int burstCountOnB = 5;
    private float spamTimer;
#endif

    private ParticleSystem ps;
    private float timer;
    private float showerTimeLeft;
    private float showerSubTimer;
    private Vector3 radiantDir;

    void Awake()
    {
        ps = GetComponent<ParticleSystem>();
        ps.Play();
        ResetTimer();
    }

    void Update()
    {
#if UNITY_EDITOR
        if (enableDebugHotkeys)
        {
            spamTimer -= Time.deltaTime;

            if (Input.GetKeyDown(KeyCode.M) || (Input.GetKey(KeyCode.M) && spamTimer <= 0f))
            {
                SpawnMeteor(Random.value < bolideChance, true, false);
                spamTimer = holdSpamInterval;
            }

            if (Input.GetKeyDown(KeyCode.B))
            {
                StartMeteorShower(true);
                for (int i = 0; i < burstCountOnB; i++)
                    SpawnMeteor(Random.value < bolideChance * 1.5f, false, true);
                spamTimer = holdSpamInterval;
            }
            else if (Input.GetKey(KeyCode.B) && spamTimer <= 0f)
            {
                Camera cam = Camera.main;
                if (cam != null)
                    radiantDir = GetHighForwardDir(cam, 1.45f);

                SpawnMeteor(Random.value < bolideChance * 1.5f, false, true);
                spamTimer = holdSpamInterval;
            }
        }
#endif

        if (showerTimeLeft > 0f)
        {
            showerTimeLeft -= Time.deltaTime;
            showerSubTimer -= Time.deltaTime;
            if (showerSubTimer <= 0f)
            {
                SpawnMeteor(Random.value < bolideChance * 1.5f, false, true);
                showerSubTimer = Random.Range(showerInterval * 0.5f, showerInterval * 1.5f);
            }
            return;
        }

        timer -= Time.deltaTime;
        if (timer <= 0f)
        {
            if (Random.value < showerChance)
                StartMeteorShower(false);
            else
                SpawnMeteor(Random.value < bolideChance, false, false);

            ResetTimer();
        }
    }

#if UNITY_EDITOR
    Vector3 GetHighForwardDir(Camera cam, float elevation)
    {
        Vector3 flatForward = new Vector3(cam.transform.forward.x, 0f, cam.transform.forward.z);
        if (flatForward.sqrMagnitude < 0.001f) flatForward = Vector3.forward;
        flatForward.Normalize();

        return (flatForward + Vector3.up * elevation).normalized;
    }
#endif

    public void StartMeteorShower(bool inFrontOfCamera = false)
    {
        showerTimeLeft = showerDuration;
        showerSubTimer = showerInterval;

#if UNITY_EDITOR
        Camera cam = Camera.main;
        if (inFrontOfCamera && cam != null)
        {
            radiantDir = GetHighForwardDir(cam, 1.45f);
            return;
        }
#endif

        radiantDir = Random.onUnitSphere;
        radiantDir.y = Mathf.Lerp(0.75f, 0.9f, Mathf.Abs(radiantDir.y));
        radiantDir.Normalize();
    }

    void ResetTimer()
    {
        timer = Random.Range(minDelay, maxDelay);
    }

    void SpawnMeteor(bool isBolide, bool inFrontOfCamera, bool useRadiant)
    {
        Camera cam = Camera.main;
        Vector3 center = cam != null ? cam.transform.position : Vector3.zero;

        float meteorSpeed = isBolide ? speed * 0.8f : speed * Random.Range(0.85f, 1.25f);
        float meteorLife = isBolide ? lifetime * 1.25f : lifetime * Random.Range(0.7f, 1.0f);

        Vector3 spawnPos;
        Vector3 tangent;
        Vector3 refNormal;

        if (useRadiant)
        {
            Vector3 radRight = Vector3.Cross(Vector3.up, radiantDir);
            if (radRight.sqrMagnitude < 0.001f) radRight = Vector3.right;
            radRight.Normalize();

            Vector3 radDown = Vector3.Cross(radRight, radiantDir).normalized;

            float sideSign = Random.value < 0.5f ? -1f : 1f;
            float fanRad = sideSign * Random.Range(52f, 82f) * Mathf.Deg2Rad;
            Vector3 fanDir = (radDown * Mathf.Cos(fanRad) + radRight * Mathf.Sin(fanRad)).normalized;

            float startArc = Random.Range(12f, 24f) * Mathf.Deg2Rad;
            Vector3 startDir = (radiantDir * Mathf.Cos(startArc) + fanDir * Mathf.Sin(startArc)).normalized;

            tangent = (-radiantDir * Mathf.Sin(startArc) + fanDir * Mathf.Cos(startArc)).normalized;
            spawnPos = center + startDir * skyRadius;
            refNormal = startDir;
            meteorLife *= 0.85f;
        }
        else
        {
            Vector3 endDir;
            if (inFrontOfCamera && cam != null)
            {
                Vector3 flatForward = new Vector3(cam.transform.forward.x, 0f, cam.transform.forward.z);
                if (flatForward.sqrMagnitude < 0.001f) flatForward = Vector3.forward;
                flatForward.Normalize();
                Vector3 flatRight = Vector3.Cross(Vector3.up, flatForward).normalized;

                float endElev = Random.Range(minEndElevation + 0.03f, maxEndElevation);
                endDir = (flatForward + flatRight * Random.Range(-0.55f, 0.55f) + Vector3.up * endElev).normalized;
            }
            else
            {
                endDir = Random.onUnitSphere;
                endDir.y = Random.Range(minEndElevation, maxEndElevation);
                endDir.Normalize();
            }

            Vector3 rightTangent = Vector3.Cross(Vector3.up, endDir);
            if (rightTangent.sqrMagnitude < 0.001f) rightTangent = Vector3.right;
            rightTangent.Normalize();

            Vector3 upTangent = Vector3.Cross(endDir, rightTangent).normalized;
            float sideSign = Random.value < 0.5f ? -1f : 1f;
            float diveRad = Random.Range(minDiveAngle, maxDiveAngle) * Mathf.Deg2Rad;

            tangent = (rightTangent * sideSign * Mathf.Cos(diveRad) - upTangent * Mathf.Sin(diveRad)).normalized;
            Vector3 endPos = center + endDir * skyRadius;
            spawnPos = endPos - tangent * (meteorSpeed * meteorLife);
            refNormal = endDir;
        }

        Vector3 meteorVel = tangent * meteorSpeed;
        float baseSize = (isBolide ? 1.35f : Random.Range(0.55f, 0.9f)) * headScale;

        Color mainColor = isBolide
            ? new Color(0.85f, 1.0f, 0.78f, 1f)
            : new Color(0.92f, 0.96f, 1f, 1f);

        var emitParams = new ParticleSystem.EmitParams();
        emitParams.position = spawnPos;
        emitParams.velocity = meteorVel;
        emitParams.startLifetime = meteorLife;
        emitParams.startSize = baseSize;
        emitParams.startColor = mainColor;
        ps.Emit(emitParams, 1);

        if (isBolide)
        {
            emitParams.startSize = baseSize * 1.5f;
            emitParams.startColor = new Color(1f, 0.96f, 0.85f, 0.65f);
            ps.Emit(emitParams, 1);

            int fragments = Random.Range(3, 6);
            for (int i = 0; i < fragments; i++)
            {
                Vector3 spread = Vector3.Cross(tangent, refNormal) * Random.Range(-0.08f, 0.08f)
                               + refNormal * Random.Range(-0.03f, 0.03f);
                Vector3 fragDir = (tangent + spread).normalized;
                if (fragDir.y > -0.08f)
                {
                    fragDir.y = -0.08f;
                    fragDir.Normalize();
                }

                var fragParams = new ParticleSystem.EmitParams();
                fragParams.position = spawnPos + tangent * Random.Range(1f, 3.5f);
                fragParams.velocity = fragDir * (meteorSpeed * Random.Range(0.65f, 0.9f));
                fragParams.startLifetime = meteorLife * Random.Range(0.45f, 0.75f);
                fragParams.startSize = baseSize * Random.Range(0.25f, 0.42f);
                fragParams.startColor = new Color(1f, 0.72f, 0.42f, 0.9f);
                ps.Emit(fragParams, 1);
            }
        }
    }
}