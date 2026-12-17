using UnityEngine;

public class PlayerController : MonoBehaviour
{
    public float moveSpeed = 1f;
    public float rotationSpeed = 10f;
    private Rigidbody rb;
    private Animator animator;
    private bool animationStarted;
    private bool wasMoving;
    // Start is called once before the first execution of Update after the MonoBehaviour is created
    void Start()
    {
        if(rb == null) rb = GetComponent<Rigidbody>();
        animator = GetComponentInChildren<Animator>();
    }

    void FixedUpdate()
    {
        float horizontal = Input.GetAxis("Horizontal");
        float vertical = Input.GetAxis("Vertical");

        Vector3 movement = new Vector3(horizontal, 0, vertical);

        bool isMoving = movement.sqrMagnitude > 0.01f;
        if (animator != null && (!animationStarted || isMoving != wasMoving))
        {
            string animationName = isMoving ? "Base Layer.Walk" : "Base Layer.Idle";
            animator.Play(animationName, 0, 0f);

            wasMoving = isMoving;
            animationStarted = true;
        }

        rb.MovePosition(
            rb.position + movement * moveSpeed * Time.fixedDeltaTime
        );

        if (movement != Vector3.zero)
        {
            Quaternion targetRotation = Quaternion.LookRotation(movement);

            rb.MoveRotation(
                Quaternion.Slerp(
                    rb.rotation,
                    targetRotation,
                    rotationSpeed * Time.fixedDeltaTime
                )
            );
        }
    }
}
