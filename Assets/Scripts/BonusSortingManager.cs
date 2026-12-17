using System.Collections.Generic;
using UnityEngine;

public sealed class BonusSortingManager : MonoBehaviour
{
    public static BonusSortingManager Instance { get; private set; }

    private readonly HashSet<long> scoredItems = new HashSet<long>();

    public int CorrectCount { get; private set; }

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(this);
            return;
        }

        Instance = this;
    }

    public bool RegisterCorrectSort(long sortingEventId)
    {
        if (sortingEventId == 0 ||
            BonusSceneManager.Instance == null ||
            !BonusSceneManager.Instance.IsPlaying ||
            !scoredItems.Add(sortingEventId))
            return false;

        CorrectCount++;
        return true;
    }

    private void OnDestroy()
    {
        if (Instance == this)
            Instance = null;
    }
}
