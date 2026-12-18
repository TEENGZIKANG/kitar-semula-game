using System.Collections.Generic;
using UnityEngine;

public sealed class BonusSortingManager : MonoBehaviour
{
    public static BonusSortingManager Instance { get; private set; }

    private readonly HashSet<long> correctlySortedItems = new HashSet<long>();
    private readonly HashSet<long> incorrectlySortedItems = new HashSet<long>();

    public int CorrectCount { get; private set; }
    public int IncorrectCount { get; private set; }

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
            !correctlySortedItems.Add(sortingEventId))
            return false;

        CorrectCount++;
        return true;
    }

    public bool RegisterIncorrectSort(long sortingEventId)
    {
        if (sortingEventId == 0 ||
            BonusSceneManager.Instance == null ||
            !BonusSceneManager.Instance.IsPlaying ||
            !incorrectlySortedItems.Add(sortingEventId))
            return false;

        IncorrectCount++;
        return true;
    }

    private void OnDestroy()
    {
        if (Instance == this)
            Instance = null;
    }
}
