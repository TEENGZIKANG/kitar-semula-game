using System.Collections;
using Unity.VisualScripting;
using UnityEngine;

public class Customer : MonoBehaviour
{
    public float moveSpeed = 1f;
    public float rotationSpeed = 10f;
    public Vector3 moveDirection = new Vector3(0.0f,0,1.0f);

    private Rigidbody rb;
    private Animator animator;
    public bool isStopped;
    public bool animationStarted;
    public bool wasMoving;
    private Vector3 queuePosition;
    private bool hasQueuePosition;
    private GameManager gameManager;
    private Vector3 target;

    private void Start()
    {
        if(gameManager ==  null)
        {
            gameManager = GameObject.FindAnyObjectByType<GameManager>();
        }
        if (rb == null) rb = GetComponent<Rigidbody>();
        if (animator == null) animator = GetComponentInChildren<Animator>();

        SetAnimationState(!isStopped);
    }

    public void Demolish()
    {
        Destroy(this.gameObject);
    }

    public void SetStopped(bool stopped)
    {
        isStopped = stopped;
        if (!stopped)
        {
            hasQueuePosition = false;
        }

        if (stopped && rb != null)
        {
            rb.linearVelocity = Vector3.zero;
            rb.angularVelocity = Vector3.zero;
        }
        SetAnimationState(!stopped);
    }

    public void SetQueuePosition(Vector3 targetPosition)
    {
        queuePosition = targetPosition;
        hasQueuePosition = true;
    }

    public void SetTargetPos(Vector3 position)
    {
        target = position;
    }

    private void FixedUpdate()
    {
        if (rb == null) return;

        if (isStopped)
        {
            if (hasQueuePosition)
            {
                Vector3 nextPosition = Vector3.MoveTowards(rb.position, queuePosition, moveSpeed * Time.fixedDeltaTime);
                rb.MovePosition(nextPosition);
                SetAnimationState((queuePosition - rb.position).sqrMagnitude > 0.01f);
            }
            else
            {
                SetAnimationState(false);
            }
            return;
        }

        Vector3 toDest = target - transform.position;
        toDest.y = 0f;
        float distance = toDest.magnitude;
        if (distance <= 0.05f)
        {
            return;
        }
        Vector3 dir = toDest / distance;

        rb.MovePosition(rb.position + dir * moveSpeed * Time.fixedDeltaTime);

        if (dir != Vector3.zero)
        {
            Quaternion targetRotation = Quaternion.LookRotation(dir);
            rb.MoveRotation(Quaternion.Slerp(rb.rotation, targetRotation, rotationSpeed * Time.fixedDeltaTime));
        }

        SetAnimationState(true);
    }

    private void OnCollisionEnter(Collision collision)
    {
        if (collision.gameObject.GetComponent<Counter>() != null ||
            collision.gameObject.GetComponentInParent<Counter>() != null)
        {
            StopAtCounter();

        }
    }

    private void OnTriggerEnter(Collider other)
    {
        if (other.GetComponent<Counter>() != null ||
            other.GetComponentInParent<Counter>() != null)
        {
            StopAtCounter();
        }

        if (other.GetComponent<Customer>() != null ||
        other.GetComponentInParent<Customer>() != null)
        {
            StopAtCounter();
        }
    }

    private void StopAtCounter()
    {
        isStopped = true;

        if (rb != null)
        {
            rb.linearVelocity = Vector3.zero;
            rb.angularVelocity = Vector3.zero;
        }

        SetAnimationState(false);
    }

    private void SetAnimationState(bool moving)
    {
        if (animator == null) return;

        if (!animationStarted || moving != wasMoving)
        {
            string animationName = moving ? "Base Layer.Walk" : "Base Layer.Idle";
            animator.Play(animationName, 0, 0f);
            wasMoving = moving;
            animationStarted = true;
        }
    }
}
