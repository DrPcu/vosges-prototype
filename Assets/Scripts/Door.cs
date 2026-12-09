using UnityEngine;

public class Door : MonoBehaviour, IInteractable
{
    public float openAngle = 90f;
    public float smoothSpeed = 5f;
    public AudioClip openSound;
    public AudioClip closeSound;
    private bool isOpen = false;
    private Quaternion closedRotation;
    private Quaternion openRotation;
    private AudioSource audioSource;
    // Start is called once before the first execution of Update after the MonoBehaviour is created
    void Start()
    {
        audioSource = GetComponent<AudioSource>();
        closedRotation = transform.localRotation;
        openRotation = closedRotation * Quaternion.Euler(0f, 0f, openAngle);
    }



    // Update is called once per frame
    void Update()
    {
        Quaternion targetRotation;
        if (isOpen)
        {
            targetRotation = openRotation;
        }
        else
        {
            targetRotation = closedRotation;
        }
        transform.localRotation = Quaternion.Lerp(transform.localRotation, targetRotation, (smoothSpeed * Time.deltaTime));
    }

    public void Interact()
    {
        isOpen = !isOpen;
        if (audioSource != null) {
            if (isOpen)
            {
                audioSource.PlayOneShot(openSound);
            }
            else
            {
                audioSource.PlayOneShot(closeSound);
            }
        }
    }
}