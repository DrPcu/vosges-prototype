using UnityEngine;

public class PlayerInteract : MonoBehaviour
{
    public float interactDistance = 3f;
    public GameObject interactPrompt; // сюда перетащим наш текст

    void Update()
    {
        RaycastHit hit;

        // 1. Пускаем луч каждый кадр
        if (Physics.Raycast(transform.position, transform.forward, out hit, interactDistance))
        {
            IInteractable interactable = hit.collider.GetComponent<IInteractable>();

            if (interactable != null)
            {
                // Смотрим на радио — показываем подсказку
                interactPrompt.SetActive(true);

                // И только теперь проверяем нажатие E
                if (Input.GetKeyDown(KeyCode.E))
                {
                    interactable.Interact();
                }

                return; // выходим из Update, чтобы не сработала строчка скрытия ниже
            }
        }

        // 2. Если луч никуда не попал или попал не в радио — прячем подсказку
        interactPrompt.SetActive(false);
    }
}