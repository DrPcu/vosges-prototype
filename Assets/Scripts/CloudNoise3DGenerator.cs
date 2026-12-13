#if UNITY_EDITOR
using UnityEditor;
using UnityEngine;

public class CloudNoise3DGenerator : EditorWindow
{
    private int _resolution = 64;
    private int _seed = 1337;
    private string _savePath = "Assets/CloudNoise3D.asset";

    [MenuItem("Tools/Generate Cloud 3D Noise Asset")]
    public static void ShowWindow()
    {
        GetWindow<CloudNoise3DGenerator>("Cloud 3D Noise");
    }

    private void OnGUI()
    {
        GUILayout.Label("Генератор тайловой 3D-текстуры для облаков", EditorStyles.boldLabel);
        _resolution = EditorGUILayout.IntPopup("Разрешение", _resolution, new[] { "64 (1 MB)", "96 (3.5 MB)", "128 (8 MB)" }, new[] { 64, 96, 128 });
        _seed = EditorGUILayout.IntField("Seed", _seed);
        _savePath = EditorGUILayout.TextField("Путь сохранения", _savePath);

        if (GUILayout.Button("Сгенерировать и сохранить .asset", GUILayout.Height(32)))
        {
            GenerateAndSave();
        }
    }

    private void GenerateAndSave()
    {
        int size = _resolution;
        Texture3D tex = new Texture3D(size, size, size, TextureFormat.RGBA32, false)
        {
            wrapMode = TextureWrapMode.Repeat,
            filterMode = FilterMode.Bilinear,
            anisoLevel = 0
        };

        Color32[] colors = new Color32[size * size * size];
        float invSize = 1f / size;

        for (int z = 0; z < size; z++)
        {
            EditorUtility.DisplayProgressBar("Генерация CloudNoise3D", $"Слой {z + 1} / {size}", (float)z / size);
            float fz = z * invSize;

            for (int y = 0; y < size; y++)
            {
                float fy = y * invSize;

                for (int x = 0; x < size; x++)
                {
                    float fx = x * invSize;
                    Vector3 uvw = new Vector3(fx, fy, fz);

                    // R: 3-октавный тайловый Value/Perlin FBM (основная форма облаков и weatherMap)
                    float r = TileableFbm(uvw, 4, 3, _seed);

                    // G: 2-октавный тайловый Worley (клубы кучевых облаков)
                    float w1 = TileableWorley(uvw, 4, _seed + 17);
                    float w2 = TileableWorley(uvw, 8, _seed + 53);
                    float g = Mathf.Clamp01(w1 * 0.68f + w2 * 0.32f);

                    // B: Высокочастотный Worley для эрозии и аниме-контуров
                    float b = TileableWorley(uvw, 10, _seed + 97);

                    // A: Сдвинутый шум для вектора деформации (warp) и мелких клочьев
                    float a = TileableFbm(uvw + new Vector3(0.37f, 0.71f, 0.19f), 3, 2, _seed + 131);

                    int idx = x + size * (y + size * z);
                    colors[idx] = new Color32(
                        (byte)(Mathf.Clamp01(r) * 255f),
                        (byte)(Mathf.Clamp01(g) * 255f),
                        (byte)(Mathf.Clamp01(b) * 255f),
                        (byte)(Mathf.Clamp01(a) * 255f)
                    );
                }
            }
        }

        EditorUtility.ClearProgressBar();

        tex.SetPixels32(colors);
        tex.Apply(false, true);

        AssetDatabase.CreateAsset(tex, _savePath);
        AssetDatabase.SaveAssets();
        AssetDatabase.Refresh();
        EditorGUIUtility.PingObject(tex);
    }

    private static float TileableFbm(Vector3 uvw, int baseFreq, int octaves, int seed)
    {
        float sum = 0f;
        float amp = 0.5f;
        float norm = 0f;
        int freq = baseFreq;

        for (int o = 0; o < octaves; o++)
        {
            sum += amp * TileableValueNoise(uvw * freq, freq, seed + o * 31);
            norm += amp;
            amp *= 0.5f;
            freq *= 2;
        }
        return sum / norm;
    }

    private static float TileableValueNoise(Vector3 p, int period, int seed)
    {
        int x0 = Mathf.FloorToInt(p.x);
        int y0 = Mathf.FloorToInt(p.y);
        int z0 = Mathf.FloorToInt(p.z);

        float fx = p.x - x0;
        float fy = p.y - y0;
        float fz = p.z - z0;

        fx = fx * fx * (3f - 2f * fx);
        fy = fy * fy * (3f - 2f * fy);
        fz = fz * fz * (3f - 2f * fz);

        int ix0 = Mod(x0, period);
        int iy0 = Mod(y0, period);
        int iz0 = Mod(z0, period);
        int ix1 = Mod(x0 + 1, period);
        int iy1 = Mod(y0 + 1, period);
        int iz1 = Mod(z0 + 1, period);

        float c000 = Hash(ix0, iy0, iz0, seed);
        float c100 = Hash(ix1, iy0, iz0, seed);
        float c010 = Hash(ix0, iy1, iz0, seed);
        float c110 = Hash(ix1, iy1, iz0, seed);
        float c001 = Hash(ix0, iy0, iz1, seed);
        float c101 = Hash(ix1, iy0, iz1, seed);
        float c011 = Hash(ix0, iy1, iz1, seed);
        float c111 = Hash(ix1, iy1, iz1, seed);

        float x00 = Mathf.Lerp(c000, c100, fx);
        float x10 = Mathf.Lerp(c010, c110, fx);
        float x01 = Mathf.Lerp(c001, c101, fx);
        float x11 = Mathf.Lerp(c011, c111, fx);

        return Mathf.Lerp(Mathf.Lerp(x00, x10, fy), Mathf.Lerp(x01, x11, fy), fz);
    }

    private static float TileableWorley(Vector3 uvw, int cells, int seed)
    {
        Vector3 p = uvw * cells;
        int cx = Mathf.FloorToInt(p.x);
        int cy = Mathf.FloorToInt(p.y);
        int cz = Mathf.FloorToInt(p.z);

        float minDistSq = 8f;

        for (int dz = -1; dz <= 1; dz++)
        {
            int nz = Mod(cz + dz, cells);
            for (int dy = -1; dy <= 1; dy++)
            {
                int ny = Mod(cy + dy, cells);
                for (int dx = -1; dx <= 1; dx++)
                {
                    int nx = Mod(cx + dx, cells);

                    float ox = Hash(nx, ny, nz, seed);
                    float oy = Hash(nx, ny, nz, seed + 101);
                    float oz = Hash(nx, ny, nz, seed + 202);

                    Vector3 feature = new Vector3(cx + dx + ox, cy + dy + oy, cz + dz + oz);
                    Vector3 diff = feature - p;
                    float d2 = diff.sqrMagnitude;
                    if (d2 < minDistSq) minDistSq = d2;
                }
            }
        }

        return 1f - Mathf.Clamp01(Mathf.Sqrt(minDistSq) * 1.15f);
    }

    private static int Mod(int x, int m)
    {
        int r = x % m;
        return r < 0 ? r + m : r;
    }

    private static float Hash(int x, int y, int z, int seed)
    {
        uint h = (uint)(x * 374761393 + y * 668265263 + z * 2147483647 + seed * 1274126177);
        h = (h ^ (h >> 13)) * 1274126177u;
        return ((h ^ (h >> 16)) & 0x00FFFFFFu) / 16777216f;
    }
}
#endif