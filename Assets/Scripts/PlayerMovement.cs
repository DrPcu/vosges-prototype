using UnityEngine;

public class PlayerMovement : MonoBehaviour
{
    public float speed = 5f;
    public float sprintSpeed = 10f;
    public float jumpForce = 5f;
    public float gravity = -9.81f;
    public float crouchSpeed = 2.5f;
    public float normalHeight = 2f;
    public float crouchHeight = 1f;
    public float crouchTransitionSpeed = 10f;
    public Transform playerCamera;
    public float standingCameraY = 0.6f;
    public float crouchCameraY = -0.1f;
    private Vector3 velocity;
    private CharacterController controller;

    void Start()
    {
        controller = GetComponent<CharacterController>();
    }

    void Update()
    {
        if(controller.isGrounded && velocity.y < 0)
        {
            velocity.y = -2f;
        }
        float x = Input.GetAxis("Horizontal");
        float z = Input.GetAxis("Vertical");

        float targetHeight;
        float targetCameraY;
        float currentSpeed;
        
        if (Input.GetKey(KeyCode.LeftControl))
        {
            currentSpeed = crouchSpeed;
            targetHeight = crouchHeight;
            targetCameraY = crouchCameraY;
        }
        else if (Input.GetKey(KeyCode.LeftShift))
        {
            currentSpeed = sprintSpeed;
            targetHeight = normalHeight;
            targetCameraY = standingCameraY;
        }
        else
        {
            currentSpeed = speed;
            targetHeight = normalHeight;
            targetCameraY= standingCameraY;
        }

        controller.height = Mathf.Lerp(controller.height, targetHeight, crouchTransitionSpeed * Time.deltaTime);
        controller.center = new Vector3(0f, (controller.height - normalHeight) / 2f, 0f);
        float newCameraY = Mathf.Lerp(playerCamera.localPosition.y, targetCameraY, crouchTransitionSpeed * Time.deltaTime);
        playerCamera.localPosition = new Vector3(0f, newCameraY, 0f);

        if (Input.GetKeyDown(KeyCode.Space) && controller.isGrounded)
        {
            velocity.y = jumpForce;
        }
        

        Vector3 move = transform.right * x + transform.forward * z;
        controller.Move(move * currentSpeed * Time.deltaTime);
        velocity.y += gravity * Time.deltaTime;
        controller.Move(velocity * Time.deltaTime);
    }
}