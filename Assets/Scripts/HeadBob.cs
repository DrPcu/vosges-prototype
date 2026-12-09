using UnityEngine;

public class HeadBob : MonoBehaviour
{
    public float bobSpeed = 10f;
    public float bobAmountY = 0.05f;
    public float bobAmountX = 0.03f;
    private CharacterController controller;
    private float timer = 0f;
    // Start is called once before the first execution of Update after the MonoBehaviour is created
    void Start()
    {
        controller = GetComponentInParent<CharacterController>();
    }

    // Update is called once per frame
    void Update()
    {
        Vector3 horizontalVelocity = new Vector3(controller.velocity.x, 0f, controller.velocity.z);
        if (controller.isGrounded && horizontalVelocity.magnitude > 0.1f)
        {
            timer += Time.deltaTime * bobSpeed;
            float offsetY = Mathf.Sin(timer) * bobAmountY;
            float offsetX = Mathf.Cos(timer * 0.5f) * bobAmountX;
            transform.localPosition = new Vector3(offsetX, offsetY, 0f);
        }
        else
        {
            timer = 0f;
            transform.localPosition = Vector3.Lerp(transform.localPosition, Vector3.zero, Time.deltaTime * 5f);
        }
    }
}
