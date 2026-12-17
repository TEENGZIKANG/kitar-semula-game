using UnityEngine;
using System.Collections.Generic;

/// <summary>
/// Builds and controls the town map, factory plots, and scene transitions.
/// </summary>
public class TownMapController : MonoBehaviour
{
    [Header("Map Setup")]
    public GameObject housePrefab;
    public string factorySceneName = "GameScene";
    public float interactionDistance = 4.5f;

    private static readonly Vector3 StarterFactoryPosition = new Vector3(18f, 0f, 11f);

    private Transform player;
    private Camera mapCamera;
    private int nearbySlot = -1;
    private GUIStyle panelStyle;
    private GUIStyle headingStyle;
    private GUIStyle bodyStyle;
    private Texture2D panelTexture;
    private readonly List<Transform> mapLabels = new List<Transform>();

    private void Start()
    {
        if (housePrefab == null)
            housePrefab = Resources.Load<GameObject>("House");

        BuildTown();
        SetupCamera();
    }

    private void Update()
    {
        if (player == null)
        {
            GameObject townPlayer = GameObject.FindGameObjectWithTag("Player");
            if (townPlayer != null)
                player = townPlayer.transform;
        }

        UpdateNearbySlot();
        FaceLabelsToCamera();

        if (nearbySlot >= 0 && Input.GetKeyDown(KeyCode.E))
            UseSlot();
    }

    private void BuildTown()
    {
        CreateBlock("Town Green", new Vector3(0f, -0.35f, 0f), new Vector3(100f, 0.6f, 82f), new Color(0.39f, 0.62f, 0.34f));
        CreateRoadNetwork();
        CreateResidentialArea();
        CreateIndustrialArea();
        CreateTownPark();
        CreateRiverAndBridge();

        CreateFactoryEntrance();

        Vector3[] treePositions =
        {
            new Vector3(-46, 0, -30), new Vector3(-42, 0, -20), new Vector3(-45, 0, -8),
            new Vector3(-45, 0, 8), new Vector3(-45, 0, 22), new Vector3(-38, 0, 34),
            new Vector3(-25, 0, 35), new Vector3(-10, 0, 35), new Vector3(4, 0, 35),
            new Vector3(20, 0, 35), new Vector3(36, 0, 34), new Vector3(46, 0, 27),
            new Vector3(46, 0, 12), new Vector3(46, 0, -4), new Vector3(46, 0, -18),
            new Vector3(46, 0, -32), new Vector3(30, 0, -36), new Vector3(12, 0, -36),
            new Vector3(-4, 0, -36), new Vector3(-18, 0, -36)
        };
        for (int i = 0; i < treePositions.Length; i++)
            CreateTree(treePositions[i], i);

        CreateWorldLabel("RESIDENTIAL AREA", new Vector3(-25f, 4.6f, 26f), 0.42f, new Color(0.45f, 0.78f, 1f));
        CreateWorldLabel("INDUSTRIAL AREA", new Vector3(24f, 8.5f, 30f), 0.48f, new Color(1f, 0.61f, 0.19f));
    }

    private void CreateRoadNetwork()
    {
        Color asphalt = new Color(0.22f, 0.25f, 0.28f);
        Color sidewalk = new Color(0.72f, 0.73f, 0.68f);
        Color lanePaint = new Color(0.91f, 0.88f, 0.72f);

        CreateBlock("Town Main Avenue", new Vector3(0f, -0.015f, -2f), new Vector3(100f, 0.12f, 5.2f), asphalt);
        CreateBlock("North South Avenue", new Vector3(7f, -0.01f, 0f), new Vector3(5.2f, 0.13f, 76f), asphalt);
        CreateBlock("Residential Street North", new Vector3(-24f, 0f, 12f), new Vector3(36f, 0.12f, 2.8f), asphalt);
        CreateBlock("Residential Street South", new Vector3(-24f, 0f, 27f), new Vector3(36f, 0.12f, 2.8f), asphalt);
        CreateBlock("Residential Connector", new Vector3(-24f, 0f, 19.5f), new Vector3(2.8f, 0.12f, 18f), asphalt);
        CreateBlock("Factory Access Road", new Vector3(25f, 0f, 13f), new Vector3(37f, 0.12f, 3.4f), asphalt);
        CreateBlock("Factory Plot Access", new Vector3(32f, 0f, -12f), new Vector3(3.2f, 0.12f, 23f), asphalt);
        CreateBlock("Factory Plot Southern Access", new Vector3(30f, 0f, -27f), new Vector3(40f, 0.12f, 3.2f), asphalt);

        CreateBlock("Main Avenue North Walk", new Vector3(0f, 0.03f, 1.9f), new Vector3(100f, 0.1f, 0.65f), sidewalk);
        CreateBlock("Main Avenue South Walk", new Vector3(0f, 0.03f, -5.9f), new Vector3(100f, 0.1f, 0.65f), sidewalk);
        CreateBlock("Factory Walkway", new Vector3(25f, 0.04f, 15.7f), new Vector3(38f, 0.12f, 0.65f), sidewalk);

        for (int x = -42; x <= 42; x += 7)
        {
            GameObject dash = CreateBlock("Avenue Lane Marking", new Vector3(x, 0.055f, -2f),
                new Vector3(3f, 0.025f, 0.13f), lanePaint);
            RemoveCollider(dash);
        }

        CreateCrosswalk(new Vector3(6.8f, 0.065f, -2f), true);
        CreateCrosswalk(new Vector3(-7f, 0.065f, -2f), true);
        CreateCrosswalk(new Vector3(-24f, 0.065f, 12f), false);
    }

    private void CreateCrosswalk(Vector3 center, bool acrossMainRoad)
    {
        int stripeCount = 7;
        for (int i = 0; i < stripeCount; i++)
        {
            Vector3 offset = acrossMainRoad
                ? new Vector3((i - (stripeCount - 1) * 0.5f) * 0.48f, 0f, 0f)
                : new Vector3(0f, 0f, (i - (stripeCount - 1) * 0.5f) * 0.48f);
            Vector3 scale = acrossMainRoad ? new Vector3(0.22f, 0.025f, 2.8f) : new Vector3(2.8f, 0.025f, 0.22f);
            GameObject stripe = CreateBlock("Crosswalk Stripe", center + offset, scale, Color.white);
            RemoveCollider(stripe);
        }
    }

    private void CreateResidentialArea()
    {
        Vector3[] houses =
        {
            new Vector3(-38f, 0f, 5f), new Vector3(-25f, 0f, 5f), new Vector3(-12f, 0f, 5f),
            new Vector3(-38f, 0f, 20f), new Vector3(-25f, 0f, 20f), new Vector3(-12f, 0f, 20f)
        };

        Color[] houseColors =
        {
            new Color(0.85f, 0.7f, 0.51f), new Color(0.71f, 0.79f, 0.83f),
            new Color(0.86f, 0.78f, 0.64f), new Color(0.8f, 0.68f, 0.56f),
            new Color(0.72f, 0.79f, 0.72f), new Color(0.84f, 0.75f, 0.59f)
        };

        for (int i = 0; i < houses.Length; i++)
        {
            GameObject yard = CreateBlock("Residential Yard " + (i + 1), houses[i] + Vector3.down * 0.08f,
                new Vector3(10f, 0.16f, 9f), new Color(0.48f, 0.67f, 0.39f));
            RemoveCollider(yard);
            CreateResidentialHouse(houses[i] + new Vector3(0f, 0.06f, 0.6f), i, houseColors[i]);
            CreateFrontYardFence(houses[i]);
        }
    }

    private void CreateResidentialHouse(Vector3 position, int index, Color wallColor)
    {
        GameObject body;
        if (housePrefab != null)
        {
            body = Instantiate(housePrefab, position + Vector3.up * 1.1f, Quaternion.identity);
            body.name = "Residential House " + (index + 1);
            body.transform.localScale = new Vector3(2.8f, 2.2f, 2.5f);
            SetColor(body, wallColor);
            foreach (Collider bodyCollider in body.GetComponentsInChildren<Collider>())
                bodyCollider.enabled = false;
        }
        else
        {
            body = CreateBlock("Residential House " + (index + 1), position + Vector3.up * 1.1f,
                new Vector3(2.8f, 2.2f, 2.5f), wallColor);
            RemoveCollider(body);
        }

        Color roofColor = index % 2 == 0 ? new Color(0.69f, 0.29f, 0.18f) : new Color(0.35f, 0.49f, 0.62f);
        GameObject roofLeft = CreateBlock("House Roof Left", position + new Vector3(-0.62f, 2.35f, 0.6f),
            new Vector3(1.75f, 0.35f, 2.9f), roofColor);
        roofLeft.transform.rotation = Quaternion.Euler(0f, 0f, 32f);
        GameObject roofRight = CreateBlock("House Roof Right", position + new Vector3(0.62f, 2.35f, 0.6f),
            new Vector3(1.75f, 0.35f, 2.9f), roofColor);
        roofRight.transform.rotation = Quaternion.Euler(0f, 0f, -32f);
        RemoveCollider(roofLeft);
        RemoveCollider(roofRight);

        GameObject door = CreateBlock("House Door", position + new Vector3(0f, 0.64f, -0.69f),
            new Vector3(0.55f, 1.25f, 0.12f), new Color(0.34f, 0.22f, 0.13f));
        RemoveCollider(door);
        for (int side = -1; side <= 1; side += 2)
        {
            GameObject window = CreateBlock("House Window", position + new Vector3(side * 0.82f, 1.38f, -0.72f),
                new Vector3(0.55f, 0.55f, 0.1f), new Color(0.37f, 0.72f, 0.88f));
            RemoveCollider(window);
        }

        GameObject chimney = CreateBlock("House Chimney", position + new Vector3(0.85f, 2.65f, 1.25f),
            new Vector3(0.38f, 1.1f, 0.42f), new Color(0.58f, 0.29f, 0.2f));
        RemoveCollider(chimney);
    }

    private void CreateFrontYardFence(Vector3 center)
    {
        Color fenceColor = new Color(0.87f, 0.83f, 0.69f);
        for (int side = -1; side <= 1; side += 2)
        {
            GameObject rail = CreateBlock("Front Yard Fence Rail", center + new Vector3(side * 4.45f, 0.38f, -2.1f),
                new Vector3(0.12f, 0.65f, 4.2f), fenceColor);
            RemoveCollider(rail);
            GameObject gatePost = CreateBlock("Front Yard Fence Post", center + new Vector3(side * 2.8f, 0.4f, -3.7f),
                new Vector3(0.16f, 0.8f, 0.16f), fenceColor);
            RemoveCollider(gatePost);
        }
    }

    private void CreateIndustrialArea()
    {
        GameObject apron = CreateBlock("Industrial Concrete Apron", new Vector3(23f, -0.06f, 21f),
            new Vector3(31f, 0.2f, 25f), new Color(0.55f, 0.57f, 0.56f));
        RemoveCollider(apron);

        CreateBlock("Factory Main Hall", new Vector3(21f, 2.65f, 23f), new Vector3(17f, 5.2f, 11f),
            new Color(0.73f, 0.77f, 0.78f));
        CreateBlock("Factory Main Roof", new Vector3(21f, 5.4f, 23f), new Vector3(18f, 0.45f, 12f),
            new Color(0.27f, 0.48f, 0.64f));
        CreateBlock("Factory Side Hall", new Vector3(13f, 1.9f, 20f), new Vector3(7f, 3.7f, 10f),
            new Color(0.66f, 0.71f, 0.72f));
        CreateBlock("Factory Side Roof", new Vector3(13f, 3.95f, 20f), new Vector3(7.8f, 0.4f, 10.8f),
            new Color(0.31f, 0.53f, 0.68f));

        for (int x = 15; x <= 27; x += 4)
        {
            GameObject window = CreateBlock("Factory Window", new Vector3(x, 3.5f, 17.36f),
                new Vector3(1.65f, 1.05f, 0.12f), new Color(0.32f, 0.66f, 0.79f));
            RemoveCollider(window);
        }

        GameObject loadingDoor = CreateBlock("Factory Loading Door", new Vector3(21f, 1.55f, 17.25f),
            new Vector3(3.1f, 2.9f, 0.18f), new Color(0.35f, 0.4f, 0.42f));
        RemoveCollider(loadingDoor);

        CreateChimney(new Vector3(27.5f, 6.9f, 25f), 8f);
        CreateChimney(new Vector3(31f, 6.2f, 25f), 6.8f);
        CreateFactoryFence();
        CreateWorldLabel("RECYCLING\nFACTORY", new Vector3(20f, 8.3f, 16.5f), 0.42f,
            new Color(0.98f, 0.98f, 0.9f));
    }

    private void CreateChimney(Vector3 position, float height)
    {
        GameObject stack = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        stack.name = "Factory Chimney";
        stack.transform.position = position;
        stack.transform.localScale = new Vector3(0.72f, height * 0.5f, 0.72f);
        SetColor(stack, new Color(0.69f, 0.72f, 0.73f));
        RemoveCollider(stack);

        GameObject cap = CreateBlock("Chimney Warning Band", position + new Vector3(0f, height * 0.5f - 0.2f, 0f),
            new Vector3(0.85f, 0.38f, 0.85f), new Color(0.8f, 0.24f, 0.17f));
        RemoveCollider(cap);
    }

    private void CreateFactoryFence()
    {
        Color fenceColor = new Color(0.22f, 0.27f, 0.29f);
        for (int x = 8; x <= 16; x += 2)
        {
            GameObject post = CreateBlock("Industrial Fence Post", new Vector3(x, 0.85f, 7f),
                new Vector3(0.16f, 1.7f, 0.16f), fenceColor);
            RemoveCollider(post);
        }

        for (int x = 29; x <= 38; x += 2)
        {
            GameObject post = CreateBlock("Industrial Fence Post", new Vector3(x, 0.85f, 7f),
                new Vector3(0.16f, 1.7f, 0.16f), fenceColor);
            RemoveCollider(post);
        }

        GameObject leftRail = CreateBlock("Industrial Fence Rail", new Vector3(12f, 1.25f, 7f),
            new Vector3(8f, 0.12f, 0.12f), new Color(0.92f, 0.58f, 0.17f));
        GameObject rightRail = CreateBlock("Industrial Fence Rail", new Vector3(33.5f, 1.25f, 7f),
            new Vector3(9f, 0.12f, 0.12f), new Color(0.92f, 0.58f, 0.17f));
        RemoveCollider(leftRail);
        RemoveCollider(rightRail);
    }

    private void CreateTownPark()
    {
        GameObject park = CreateBlock("Central Residential Park", new Vector3(-5f, -0.03f, 14f),
            new Vector3(10f, 0.2f, 10f), new Color(0.48f, 0.68f, 0.39f));
        RemoveCollider(park);

        GameObject fountainBase = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        fountainBase.name = "Park Fountain Basin";
        fountainBase.transform.position = new Vector3(-5f, 0.18f, 14f);
        fountainBase.transform.localScale = new Vector3(3.5f, 0.22f, 3.5f);
        SetColor(fountainBase, new Color(0.82f, 0.82f, 0.75f));

        GameObject water = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        water.name = "Park Fountain Water";
        water.transform.position = new Vector3(-5f, 0.43f, 14f);
        water.transform.localScale = new Vector3(2.75f, 0.1f, 2.75f);
        SetColor(water, new Color(0.25f, 0.69f, 0.82f));
        RemoveCollider(water);
    }

    private void CreateRiverAndBridge()
    {
        GameObject river = CreateBlock("Blue River", new Vector3(-37f, -0.04f, -35f),
            new Vector3(27f, 0.12f, 8f), new Color(0.14f, 0.57f, 0.78f));
        RemoveCollider(river);

        GameObject northBank = CreateBlock("River North Bank", new Vector3(-37f, 0f, -30.7f),
            new Vector3(27f, 0.2f, 0.7f), new Color(0.74f, 0.69f, 0.5f));
        GameObject southBank = CreateBlock("River South Bank", new Vector3(-37f, 0f, -39.3f),
            new Vector3(27f, 0.2f, 0.7f), new Color(0.74f, 0.69f, 0.5f));
        RemoveCollider(northBank);
        RemoveCollider(southBank);

        GameObject bridge = CreateBlock("Town Bridge", new Vector3(-37f, 0.22f, -35f),
            new Vector3(5.2f, 0.42f, 9.5f), new Color(0.34f, 0.37f, 0.38f));
        for (int side = -1; side <= 1; side += 2)
        {
            GameObject rail = CreateBlock("Bridge Railing", new Vector3(-37f + side * 2.4f, 0.78f, -35f),
                new Vector3(0.16f, 0.8f, 9.5f), new Color(0.8f, 0.8f, 0.72f));
            RemoveCollider(rail);
        }
    }

    private void CreateFactoryEntrance()
    {
        GameObject entranceRoot = new GameObject("Starter Factory Entrance");
        GameObject pad = CreateBlock("Starter Factory Entrance Pad",
            StarterFactoryPosition + Vector3.down * 0.08f,
            new Vector3(8f, 0.24f, 5f), new Color(0.59f, 0.62f, 0.61f));
        pad.transform.SetParent(entranceRoot.transform, true);
        GameObject label = CreateWorldLabel("ENTER FACTORY",
            StarterFactoryPosition + new Vector3(0f, 2f, -2.5f),
            0.4f, new Color(0.9f, 1f, 0.88f));
        label.transform.SetParent(entranceRoot.transform, true);
    }

    private void SetupCamera()
    {
        mapCamera = Camera.main;
        if (mapCamera == null)
        {
            GameObject cameraObject = new GameObject("Main Camera");
            cameraObject.tag = "MainCamera";
            mapCamera = cameraObject.AddComponent<Camera>();
            cameraObject.AddComponent<AudioListener>();
        }

        mapCamera.orthographic = true;
        mapCamera.orthographicSize = 43f;
        Vector3 overviewCenter = new Vector3(0f, 0f, -1f);
        mapCamera.transform.position = overviewCenter + new Vector3(48f, 76f, -58f);
        mapCamera.transform.rotation = Quaternion.LookRotation(overviewCenter - mapCamera.transform.position, Vector3.up);

        if (FindFirstObjectByType<Light>() == null)
        {
            GameObject lightObject = new GameObject("Town Sun");
            Light sunlight = lightObject.AddComponent<Light>();
            sunlight.type = LightType.Directional;
            sunlight.intensity = 1.25f;
            lightObject.transform.rotation = Quaternion.Euler(50f, -35f, 0f);
        }
    }

    private void FaceLabelsToCamera()
    {
        if (mapCamera == null)
            return;

        for (int i = mapLabels.Count - 1; i >= 0; i--)
        {
            if (mapLabels[i] == null)
            {
                mapLabels.RemoveAt(i);
                continue;
            }

            mapLabels[i].rotation = Quaternion.LookRotation(
                mapLabels[i].position - mapCamera.transform.position,
                Vector3.up
            );
        }
    }

    private void UpdateNearbySlot()
    {
        nearbySlot = -1;
        if (player == null)
            return;

        Vector3 interactionPoint = StarterFactoryPosition + new Vector3(0f, 0f, -3f);
        float distance = Vector2.Distance(
            new Vector2(player.position.x, player.position.z),
            new Vector2(interactionPoint.x, interactionPoint.z));
        if (distance <= interactionDistance)
            nearbySlot = 0;
    }

    private void UseSlot()
    {
        GameAudioSettings.PlayClick();
        GameManager.LoadSceneFromTrigger(factorySceneName);
    }

    private void OnGUI()
    {
        EnsureStyles();
        int width = Mathf.Min(270, Screen.width - 32);
        GUI.Box(new Rect(16f, 16f, width, 86f), GUIContent.none, panelStyle);
        GUI.Label(new Rect(32f, 26f, width - 32f, 30f), "TOWN MAP", headingStyle);

        Rect legend = new Rect(16f, 112f, width, 152f);
        GUI.Box(legend, GUIContent.none, panelStyle);
        GUI.Label(new Rect(30f, 120f, width - 24f, 24f), "MAP KEY", bodyStyle);
        DrawLegendEntry(legend.x + 14f, legend.y + 42f, new Color(0.45f, 0.78f, 1f), "Residential Area");
        DrawLegendEntry(legend.x + 14f, legend.y + 63f, new Color(1f, 0.61f, 0.19f), "Industrial Area");
        DrawLegendEntry(legend.x + 14f, legend.y + 84f, new Color(0.94f, 0.91f, 0.77f), "Factory Entrance");
        DrawLegendEntry(legend.x + 14f, legend.y + 105f, new Color(0.36f, 0.68f, 0.25f), "Trees / Nature");
        DrawLegendEntry(legend.x + 14f, legend.y + 126f, new Color(0.6f, 0.62f, 0.62f), "Road");

        string instruction = nearbySlot == 0
            ? "Press E or the button below to enter the factory."
            : "Walk to the factory entrance and press E.";
        Rect instructionRect = new Rect(16f, Screen.height - 54f, Mathf.Min(520f, Screen.width - 32f), 38f);
        GUI.Box(instructionRect, GUIContent.none, panelStyle);
        GUI.Label(new Rect(instructionRect.x + 14f, instructionRect.y + 8f,
            instructionRect.width - 24f, 24f), instruction, bodyStyle);

        if (nearbySlot != 0)
            return;

        float panelWidth = Mathf.Min(400f, Screen.width - 32f);
        Rect actionPanel = new Rect((Screen.width - panelWidth) * 0.5f, Screen.height - 160f, panelWidth, 92f);
        GUI.Box(actionPanel, GUIContent.none, panelStyle);
        GUI.Label(new Rect(actionPanel.x + 16f, actionPanel.y + 10f, panelWidth - 32f, 26f),
            "Recycling Factory", headingStyle);
        if (GUI.Button(new Rect(actionPanel.x + 16f, actionPanel.y + 48f,
            panelWidth - 32f, 32f), "ENTER FACTORY"))
            UseSlot();
    }

    private void DrawLegendEntry(float x, float y, Color color, string text)
    {
        Color previous = GUI.color;
        GUI.color = color;
        GUI.Box(new Rect(x, y + 2f, 20f, 15f), GUIContent.none);
        GUI.color = previous;
        GUI.Label(new Rect(x + 30f, y, 190f, 20f), text, bodyStyle);
    }

    private void EnsureStyles()
    {
        if (panelStyle != null)
            return;

        panelTexture = new Texture2D(1, 1);
        panelTexture.SetPixel(0, 0, new Color(0.07f, 0.1f, 0.12f, 0.9f));
        panelTexture.Apply();
        panelStyle = new GUIStyle(GUI.skin.box);
        panelStyle.normal.background = panelTexture;
        headingStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 20,
            fontStyle = FontStyle.Bold,
            normal = { textColor = Color.white }
        };
        bodyStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 16,
            normal = { textColor = new Color(0.88f, 0.93f, 0.9f) }
        };
    }

    private void CreateTree(Vector3 position, int seed)
    {
        GameObject tree = new GameObject("Town Tree " + seed);
        GameObject trunk = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        trunk.name = "Trunk";
        trunk.transform.SetParent(tree.transform, false);
        trunk.transform.localPosition = new Vector3(0f, 1f, 0f);
        trunk.transform.localScale = new Vector3(0.38f, 1f, 0.38f);
        SetColor(trunk, new Color(0.38f, 0.23f, 0.13f));
        DestroyCollider(trunk);

        GameObject crown = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        crown.name = "Canopy";
        crown.transform.SetParent(tree.transform, false);
        crown.transform.localPosition = new Vector3(0f, 2.35f, 0f);
        crown.transform.localScale = new Vector3(1.8f, 1.7f, 1.8f);
        SetColor(crown, seed % 2 == 0 ? new Color(0.24f, 0.48f, 0.22f) : new Color(0.31f, 0.56f, 0.26f));
        DestroyCollider(crown);

        GameObject upperCrown = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        upperCrown.name = "Upper Canopy";
        upperCrown.transform.SetParent(tree.transform, false);
        upperCrown.transform.localPosition = new Vector3(0f, 3.3f, 0f);
        upperCrown.transform.localScale = Vector3.one * 1.2f;
        SetColor(upperCrown, seed % 2 == 0 ? new Color(0.29f, 0.55f, 0.25f) : new Color(0.36f, 0.62f, 0.3f));
        DestroyCollider(upperCrown);
        tree.transform.position = position;
    }

    private GameObject CreateBlock(string name, Vector3 position, Vector3 scale, Color color)
    {
        GameObject block = GameObject.CreatePrimitive(PrimitiveType.Cube);
        block.name = name;
        block.transform.position = position;
        block.transform.localScale = scale;
        SetColor(block, color);
        return block;
    }

    private GameObject CreateWorldLabel(string text, Vector3 position, float scale, Color color)
    {
        GameObject labelObject = new GameObject("Map Label - " + text.Replace('\n', ' '));
        labelObject.transform.position = position;
        labelObject.transform.localScale = Vector3.one * scale;
        TextMesh label = labelObject.AddComponent<TextMesh>();
        label.font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
        label.text = text;
        label.fontSize = 48;
        label.anchor = TextAnchor.MiddleCenter;
        label.alignment = TextAlignment.Center;
        label.color = color;
        label.characterSize = 0.12f;
        DestroyCollider(labelObject);
        mapLabels.Add(labelObject.transform);
        return labelObject;
    }

    private void SetColor(GameObject target, Color color)
    {
        Renderer renderer = target.GetComponent<Renderer>();
        if (renderer != null)
            renderer.material.color = color;
    }

    private void DestroyCollider(GameObject target)
    {
        Collider collider = target.GetComponent<Collider>();
        if (collider != null)
            Destroy(collider);
    }

    private void RemoveCollider(GameObject target)
    {
        Collider collider = target.GetComponent<Collider>();
        if (collider != null)
            collider.enabled = false;
    }
}
