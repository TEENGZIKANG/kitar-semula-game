using UnityEngine;
using System.Collections.Generic;

public class DumpsterArea : MonoBehaviour
{
    [Header("Rubbish Prefabs")]
    public GameObject[] rubbish;
    [SerializeField] private Collider spawnArea;

    [Header("Spawn Settings")]
    public float timeGap = 1.0f;
    public int maxNumber = 10;
    public float yHeight = 0.25f;
    public bool parentToArea = true;

    [HideInInspector] public int currentNumber = 0;
    private float timer;
    public List<GameObject> spawnRubbish = new List<GameObject>();

    private void Awake()
    {
        if (spawnArea == null)
        {
            spawnArea = GetComponent<Collider>();
        }
    }

    private void Start()
    {
        if (spawnArea == null || rubbish == null || rubbish.Length == 0)
        {
            enabled = false;
            return;
        }

        RandomSpawnRubbish();
    }

    public void RandomSpawnRubbish()
    {
        if (spawnArea == null || rubbish == null || rubbish.Length == 0)
        {
            return;
        }

        int index = Random.Range(0, rubbish.Length);
        GameObject prefab = rubbish[index];
        Bounds bounds = spawnArea.bounds;

        float randomX = Random.Range(bounds.min.x, bounds.max.x);
        float randomZ = Random.Range(bounds.min.z, bounds.max.z);
        Vector3 spawnPosition = new Vector3(randomX, yHeight, randomZ);

        GameObject spawned = Instantiate(prefab, spawnPosition, transform.rotation);

        if (parentToArea)
        {
            spawned.transform.SetParent(transform, true);

            // Compensate for non-uniform parent scale so the prefab keeps its original scale
            Vector3 parentScale = transform.lossyScale;
            Vector3 prefabScale = prefab.transform.localScale;
            spawned.transform.localScale = new Vector3(
                Mathf.Approximately(parentScale.x, 0f) ? prefabScale.x : prefabScale.x / parentScale.x,
                Mathf.Approximately(parentScale.y, 0f) ? prefabScale.y : prefabScale.y / parentScale.y,
                Mathf.Approximately(parentScale.z, 0f) ? prefabScale.z : prefabScale.z / parentScale.z
            );
        }
        spawnRubbish.Add(spawned);
        currentNumber += 1;
    }

    private void Update()
    {
        if (currentNumber < maxNumber)
        {
            timer += Time.deltaTime;
            if (timer >= timeGap)
            {
                RandomSpawnRubbish();
                timer = 0f;
            }
        }
    }
}