using System;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

namespace OverTheNexus.UnityMenu
{
    public enum MenuAction { NewGame, Continue, DuelHistory, Settings, About, Exit }

    public sealed class MainMenuController : MonoBehaviour
    {
        public static event Action<MenuAction> ActionInvoked;
        [SerializeField] private Button[] menuButtons = Array.Empty<Button>();
        private int selectedIndex;

        public void Bind(Button[] buttons)
        {
            menuButtons = buttons ?? Array.Empty<Button>();
            selectedIndex = 0;
            SelectCurrent();
        }

        public void Invoke(MenuAction action)
        {
            Debug.Log($"[OverTheNexus Unity Menu] {action}");
            ActionInvoked?.Invoke(action);
        }

        private void Update()
        {
            if (menuButtons == null || menuButtons.Length == 0) return;
            if (Input.GetKeyDown(KeyCode.DownArrow) || Input.GetKeyDown(KeyCode.S)) MoveSelection(1);
            else if (Input.GetKeyDown(KeyCode.UpArrow) || Input.GetKeyDown(KeyCode.W)) MoveSelection(-1);
            else if (Input.GetKeyDown(KeyCode.Return) || Input.GetKeyDown(KeyCode.KeypadEnter) || Input.GetKeyDown(KeyCode.Space))
                menuButtons[selectedIndex].onClick.Invoke();
            else if (Input.GetKeyDown(KeyCode.Escape) || Input.GetKeyDown(KeyCode.Backspace))
                Invoke(MenuAction.About);
        }

        private void MoveSelection(int direction)
        {
            selectedIndex = (selectedIndex + direction + menuButtons.Length) % menuButtons.Length;
            SelectCurrent();
        }

        private void SelectCurrent()
        {
            if (menuButtons == null || menuButtons.Length == 0) return;
            EventSystem.current?.SetSelectedGameObject(menuButtons[selectedIndex].gameObject);
        }
    }
}
