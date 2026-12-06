using UnityEngine;

public class FlashlightController : MonoBehaviour
{
    public Light flashlight;
    // Update is called once per frame
    void Update()
    {
       if(Input.GetKeyDown(KeyCode.F))
        {
            flashlight.enabled = !flashlight.enabled;
        }
    }
}
