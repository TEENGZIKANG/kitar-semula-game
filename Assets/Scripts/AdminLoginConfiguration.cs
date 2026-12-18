using UnityEngine;

[CreateAssetMenu(menuName = "Kitar Semula/Admin Login Configuration",
    fileName = "AdminLoginConfiguration")]
public sealed class AdminLoginConfiguration : ScriptableObject
{
    public string username = "admin";
    public string password = "abc123";
}
