using UnityEngine;

/// <summary>Ensures each available facility and staff position has its own world-space card.</summary>
public class FacilityInteractionUI : MonoBehaviour
{
    [Min(0.05f)] public float refreshInterval = 0.25f;
    [Min(0.1f)] public float facilityMarkerHeight = 2.1f;
    [Min(0.1f)] public float staffMarkerHeight = 2.2f;

    private float nextRefreshTime;

    private void Update()
    {
        if (Time.unscaledTime < nextRefreshTime)
            return;

        nextRefreshTime = Time.unscaledTime + Mathf.Max(0.05f, refreshInterval);
        RefreshMarkers();
    }

    private void RefreshMarkers()
    {
        foreach (Counter counter in FindObjectsByType<Counter>(FindObjectsSortMode.None))
            EnsureMarker(counter.gameObject, counter.transform, facilityMarkerHeight);

        foreach (ParkingLot parkingLot in FindObjectsByType<ParkingLot>(FindObjectsSortMode.None))
            EnsureMarker(parkingLot.gameObject, parkingLot.transform, facilityMarkerHeight);

        foreach (HireCollector collector in FindObjectsByType<HireCollector>(FindObjectsSortMode.None))
        {
            Transform anchor = collector.workerSpawnPoint != null
                ? collector.workerSpawnPoint
                : collector.transform;
            EnsureMarker(collector.gameObject, anchor, staffMarkerHeight);
        }

        foreach (HireUploadStaff uploader in FindObjectsByType<HireUploadStaff>(FindObjectsSortMode.None))
        {
            Transform anchor = uploader.workerSpawnPoint != null
                ? uploader.workerSpawnPoint
                : uploader.transform;
            EnsureMarker(uploader.gameObject, anchor, staffMarkerHeight);
        }
    }

    private static void EnsureMarker(GameObject owner, Transform anchor, float height)
    {
        if (owner == null)
            return;

        FacilityInteractionMarker marker = owner.GetComponent<FacilityInteractionMarker>();
        if (marker == null)
            marker = owner.AddComponent<FacilityInteractionMarker>();

        marker.markerAnchor = anchor;
        marker.markerHeight = height;
    }
}
