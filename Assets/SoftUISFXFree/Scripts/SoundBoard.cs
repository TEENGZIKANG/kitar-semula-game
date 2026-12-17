using System.Linq;
using UnityEngine;

namespace HeyHeyThere.SoftUISFXFree
{
    /// <summary>
    /// The demo scene: a button per sound, a tab per folder; a click plays it, with Stop and the
    /// opening card, which ? brings back (a web build adds its volume, WebVolume). Drawn with IMGUI, so
    /// it needs no input package.
    /// </summary>
    [RequireComponent(typeof(AudioSource))]
    public class SoundBoard : MonoBehaviour
    {
        [Tooltip("Each sound's folder.")]
        public string[] groups;
        public AudioClip[] clips;

        string[] tabs;
        int[][] members;  // the clips in each tab
        string[][] names;
        int tab, next;
        string playing = "";
        AudioSource source;
        bool help = true;
        string[] helpLines;

        void Start()
        {
            tabs = groups.Distinct().ToArray();
            members = tabs.Select(t => Enumerable.Range(0, clips.Length).Where(i => groups[i] == t).ToArray()).ToArray();
            names = members.Select(m => m.Select(i => Shown(clips[i])).ToArray()).ToArray();
            source = GetComponent<AudioSource>();
            helpLines = new[]
            {
                $"{clips.Length} sounds in {tabs.Length} folders, each folder a tab along the top.",
                "Click a sound to play it; click several and they play over each other. Stop silences them all.",
                "? brings this card back.",
            };
        }

        static string Shown(AudioClip clip) => clip.name.StartsWith("A_") ? clip.name.Substring("A_".Length) : clip.name;

        void OnGUI()
        {
            DemoStyle.Init();
            GUI.enabled = !help;
            if (Event.current.type == EventType.Layout)  // a new tab's buttons from the next layout pass on
                tab = next;
            float width = Screen.width - 32;
            GUILayout.BeginArea(new Rect(16, 12, width, Screen.height - 24));
            DemoStyle.Flow(width, tabs, i =>
            {
                if (GUILayout.Toggle(i == next, tabs[i], DemoStyle.Button))
                    next = i;
            });
            GUILayout.BeginHorizontal();
            if (GUILayout.Button("Stop", DemoStyle.Button, GUILayout.ExpandWidth(false)))
            {
                source.Stop();
                playing = "";
            }
            GUILayout.Label(playing == "" ? "  Click a sound to play it." : $"  Playing {playing}", DemoStyle.Hint);
            if (GUILayout.Button("?", DemoStyle.Button, GUILayout.ExpandWidth(false)))
                help = true;
            GUILayout.EndHorizontal();
            GUILayout.Space(12);
            var shown = members[tab];
            DemoStyle.Flow(width, names[tab], k =>
            {
                var clip = clips[shown[k]];
                if (!GUILayout.Button(Shown(clip), DemoStyle.Button))
                    return;
                source.PlayOneShot(clip);
                playing = $"{tabs[tab]}/{Shown(clip)} ({clip.length:0.00} s)";
            });
            GUILayout.EndArea();
            GUI.enabled = true;
            DemoStyle.Card(ref help, "Sound board: how to use this demo", helpLines);
        }
    }
}
