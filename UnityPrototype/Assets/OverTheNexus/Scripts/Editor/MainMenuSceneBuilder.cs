#if UNITY_EDITOR
using OverTheNexus.UnityMenu;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

namespace OverTheNexus.UnityMenu.Editor
{
    public static class MainMenuSceneBuilder
    {
        private const string ScenePath = "Assets/Scenes/MainMenu.unity";
        private const string BackgroundPath = "Assets/OverTheNexus/Art/MainMenuReference.png";
        private const float ReferenceWidth = 1672f;
        private const float ReferenceHeight = 941f;
        private static readonly Rect[] HitAreas =
        {
            new Rect(155, 389, 472, 79), new Rect(155, 475, 451, 65),
            new Rect(155, 547, 451, 66), new Rect(155, 619, 451, 66),
            new Rect(155, 691, 451, 65), new Rect(155, 760, 451, 64)
        };
        private static readonly MenuAction[] Actions =
        {
            MenuAction.NewGame, MenuAction.Continue, MenuAction.DuelHistory,
            MenuAction.Settings, MenuAction.About, MenuAction.Exit
        };

        [MenuItem("Over the Nexus/Build Reference-Matched Main Menu")]
        public static void Build()
        {
            var background = AssetDatabase.LoadAssetAtPath<Sprite>(BackgroundPath);
            if (background == null)
            {
                EditorUtility.DisplayDialog("Main menu setup",
                    "Reimport MainMenuReference.png with Texture Type = Sprite (2D and UI), then run this command again.", "OK");
                return;
            }

            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            var canvasObject = new GameObject("MainMenuCanvas", typeof(RectTransform), typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            var canvas = canvasObject.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.pixelPerfect = true;
            var scaler = canvasObject.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(ReferenceWidth, ReferenceHeight);
            scaler.screenMatchMode = CanvasScaler.ScreenMatchMode.MatchWidthOrHeight;
            scaler.matchWidthOrHeight = 0.5f;

            var backgroundObject = new GameObject("ReferenceArtwork", typeof(RectTransform), typeof(CanvasRenderer), typeof(Image));
            backgroundObject.transform.SetParent(canvasObject.transform, false);
            var backgroundRect = backgroundObject.GetComponent<RectTransform>();
            backgroundRect.anchorMin = Vector2.zero; backgroundRect.anchorMax = Vector2.one;
            backgroundRect.offsetMin = Vector2.zero; backgroundRect.offsetMax = Vector2.zero;
            var image = backgroundObject.GetComponent<Image>();
            image.sprite = background; image.preserveAspect = false; image.raycastTarget = false;

            var controller = new GameObject("MainMenuController").AddComponent<MainMenuController>();
            var buttons = new Button[HitAreas.Length];
            for (var i = 0; i < HitAreas.Length; i++)
            {
                var hit = HitAreas[i];
                var item = new GameObject($"HitArea_{Actions[i]}", typeof(RectTransform), typeof(CanvasRenderer), typeof(Image), typeof(Button));
                item.transform.SetParent(canvasObject.transform, false);
                var rect = item.GetComponent<RectTransform>();
                rect.anchorMin = new Vector2(0, 1); rect.anchorMax = new Vector2(0, 1); rect.pivot = new Vector2(0, 1);
                rect.anchoredPosition = new Vector2(hit.x, -hit.y); rect.sizeDelta = new Vector2(hit.width, hit.height);
                var hitImage = item.GetComponent<Image>();
                hitImage.color = new Color(1, 1, 1, 0.001f); hitImage.raycastTarget = true;
                var button = item.GetComponent<Button>();
                button.transition = Selectable.Transition.None;
                button.navigation = new Navigation { mode = Navigation.Mode.None };
                var action = Actions[i];
                button.onClick.AddListener(() => controller.Invoke(action));
                buttons[i] = button;
            }
            controller.Bind(buttons);
            if (Object.FindFirstObjectByType<EventSystem>() == null)
                new GameObject("EventSystem", typeof(EventSystem), typeof(StandaloneInputModule));
            EditorSceneManager.SaveScene(scene, ScenePath);
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
            Selection.activeGameObject = canvasObject;
            Debug.Log("Built the reference-matched menu with six transparent clickable hit areas.");
            EditorUtility.DisplayDialog("Main menu created", "Press Play to test the six menu hit areas and keyboard navigation.", "OK");
        }
    }
}
#endif
