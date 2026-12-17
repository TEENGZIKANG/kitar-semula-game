using System;
using System.Collections.Generic;
using UnityEngine;

namespace HeyHeyThere.SoftUISFXFree
{
    /// <summary>The demo scenes' IMGUI look: dark buttons with a violet pick, muted labels.</summary>
    static class DemoStyle
    {
        public static GUIStyle Button, Label, Hint, Panel, Text, Title;

        /// <summary>Call from OnGUI, where GUI.skin exists.</summary>
        public static void Init()
        {
            if (Button != null)
                return;
            Button = new GUIStyle(GUI.skin.button) { fontSize = 14, padding = new RectOffset(12, 12, 5, 5), margin = new RectOffset(0, 4, 0, 6) };
            Button.normal.background = Fill(new Color(0.16f, 0.15f, 0.24f));
            Button.hover.background = Fill(new Color(0.23f, 0.21f, 0.34f));
            Button.active.background = Button.onNormal.background = Button.onHover.background = Button.onActive.background = Fill(new Color(0.45f, 0.4f, 0.85f));
            Button.normal.textColor = Button.hover.textColor = new Color(0.8f, 0.82f, 0.92f);
            Button.active.textColor = Button.onNormal.textColor = Button.onHover.textColor = Button.onActive.textColor = Color.white;
            Label = new GUIStyle(GUI.skin.label) { fontSize = 13, alignment = TextAnchor.MiddleCenter };
            Label.normal.textColor = new Color(0.62f, 0.64f, 0.76f);
            Hint = new GUIStyle(Label) { alignment = TextAnchor.MiddleLeft };
            Panel = new GUIStyle(GUI.skin.box) { padding = new RectOffset(18, 18, 14, 14) };
            Panel.normal.background = Fill(new Color(0.08f, 0.08f, 0.12f, 0.96f));
            Text = new GUIStyle(Hint) { fontSize = 14, wordWrap = true, margin = new RectOffset(0, 0, 0, 8) };
            Text.normal.textColor = new Color(0.8f, 0.82f, 0.92f);
            Title = new GUIStyle(Text) { fontSize = 17, fontStyle = FontStyle.Bold };
            Title.normal.textColor = Color.white;
        }

        /// <summary>A toolbar of names; true when the pick changed.</summary>
        public static bool Choice(ref int value, string[] names)
        {
            int v = GUILayout.Toolbar(value, names, Button, GUI.ToolbarButtonSize.FitToContents, GUILayout.ExpandWidth(false));
            if (v == value)
                return false;
            value = v;
            return true;
        }

        /// <summary>Buttons left to right, wrapping at the width given; draw(i) draws the i-th.</summary>
        public static void Flow(float width, IList<string> names, Action<int> draw)
        {
            float used = 0f;
            GUILayout.BeginHorizontal();
            for (int i = 0; i < names.Count; i++)
            {
                float w = Button.CalcSize(new GUIContent(names[i])).x + Button.margin.horizontal;
                if (used > 0f && used + w > width)
                {
                    GUILayout.FlexibleSpace();
                    GUILayout.EndHorizontal();
                    GUILayout.BeginHorizontal();
                    used = 0f;
                }
                used += w;
                draw(i);
            }
            GUILayout.FlexibleSpace();
            GUILayout.EndHorizontal();
        }

        /// <summary>
        /// The card a demo opens with, over the scene and taking its clicks, until Start shuts it: what
        /// the demo is and how to use it. Call last in OnGUI; true while it shows.
        /// </summary>
        public static bool Card(ref bool open, string title, IList<string> lines)
        {
            if (!open)
                return false;
            GUI.color = new Color(0f, 0f, 0f, 0.55f);
            GUI.DrawTexture(new Rect(0, 0, Screen.width, Screen.height), Texture2D.whiteTexture);
            GUI.color = Color.white;
            float w = Mathf.Min(520f, Screen.width - 40f);
            GUILayout.BeginArea(new Rect((Screen.width - w) / 2f, Screen.height * 0.18f, w, Screen.height * 0.75f));
            GUILayout.BeginVertical(Panel);
            GUILayout.Label(title, Title);
            foreach (var line in lines)
                GUILayout.Label(line, Text);
            if (GUILayout.Button("Start", Button))
                open = false;
            GUILayout.EndVertical();
            GUILayout.EndArea();
            if (Event.current.type == EventType.MouseDown)
                Event.current.Use();
            return true;
        }

        static Texture2D Fill(Color c)
        {
            var t = new Texture2D(1, 1);
            t.SetPixel(0, 0, c);
            t.Apply();
            return t;
        }
    }
}
