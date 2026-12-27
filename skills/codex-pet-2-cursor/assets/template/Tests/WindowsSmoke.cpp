#include <windows.h>
#include <wtsapi32.h>
#include <cstdio>
#include "../Windows/Controls.h"

static bool start(const wchar_t* path, PROCESS_INFORMATION& process) {
    STARTUPINFOW info{};
    info.cb = sizeof(info);
    if (!CreateProcessW(path, nullptr, nullptr, nullptr, FALSE, 0, nullptr, nullptr, &info, &process)) return false;
    CloseHandle(process.hThread);
    return true;
}

static HWND ownedWindow(const wchar_t* name, DWORD pid) {
    HWND window = FindWindowW(name, nullptr);
    DWORD owner = 0;
    if (window) GetWindowThreadProcessId(window, &owner);
    return owner == pid ? window : nullptr;
}

static bool verify(HWND overlay, HWND menu, const wchar_t* path) {
    auto style = GetWindowLongPtrW(overlay, GWL_EXSTYLE);
    constexpr auto flags = WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE | WS_EX_TOPMOST;
    if ((style & flags) != flags || IsWindowVisible(menu) || !IsWindowVisible(overlay)) return false;
    std::puts("PASS transparent, non-activating desktop overlay");

    PROCESS_INFORMATION second{};
    if (!start(path, second)) return false;
    bool exited = WaitForSingleObject(second.hProcess, 5000) == WAIT_OBJECT_0;
    CloseHandle(second.hProcess);
    for (int i = 0; i < 100 && !IsWindowVisible(menu); ++i) Sleep(20);
    RECT actual{}, clipped{};
    MONITORINFO screen{};
    screen.cbSize = sizeof(screen);
    if (!exited || !IsWindowVisible(menu) || IsWindowVisible(overlay) || !GetWindowRect(menu, &actual) ||
        !GetMonitorInfoW(MonitorFromWindow(menu, MONITOR_DEFAULTTONEAREST), &screen) ||
        !IntersectRect(&clipped, &actual, &screen.rcWork) || !EqualRect(&clipped, &actual)) return false;
    std::printf("PASS relaunch opened one menu inside the work area (%ld x %ld)\n",
                actual.right - actual.left, actual.bottom - actual.top);
    for (int id = elsa::Walk; id <= elsa::Curious; ++id) {
        HWND button = GetDlgItem(menu, id);
        if (!button || !IsWindowVisible(button) || !IsWindowEnabled(button)) return false;
        SendMessageW(button, BM_CLICK, 0, 0);
        Sleep(160);
        if (!IsWindowVisible(menu) || IsWindowVisible(overlay)) return false;
    }
    std::puts("PASS all 16 action previews without revealing the desktop overlay");
    SendMessageW(menu, WM_CLOSE, 0, 0);
    if (IsWindowVisible(menu) || !IsWindowVisible(overlay)) return false;
    SendMessageW(overlay, WM_WTSSESSION_CHANGE, WTS_SESSION_LOCK, 0);
    if (IsWindowVisible(overlay)) return false;
    SendMessageW(overlay, WM_POWERBROADCAST, PBT_APMSUSPEND, 0);
    SendMessageW(overlay, WM_POWERBROADCAST, PBT_APMRESUMEAUTOMATIC, 0);
    if (IsWindowVisible(overlay)) return false;
    SendMessageW(overlay, WM_WTSSESSION_CHANGE, WTS_SESSION_UNLOCK, 0);
    if (!IsWindowVisible(overlay)) return false;
    std::puts("PASS menu dismissal, lock, suspend, resume while locked, unlock");
    return true;
}

int wmain(int argc, wchar_t** argv) {
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
    constexpr auto name = L"ElsaCursor.Overlay";
    if (argc != 2 || FindWindowW(name, nullptr)) {
        std::puts("Close Elsa Cursor first, then run WindowsSmoke.exe <path to Elsa Cursor.exe>");
        return 2;
    }
    PROCESS_INFORMATION app{};
    if (!start(argv[1], app)) return 1;
    HWND overlay = nullptr;
    for (int i = 0; i < 250 && !IsWindowVisible(overlay); ++i) {
        if (WaitForSingleObject(app.hProcess, 20) != WAIT_TIMEOUT) break;
        overlay = ownedWindow(name, app.dwProcessId);
    }
    HWND menu = ownedWindow(L"ElsaCursor.Controls", app.dwProcessId);
    bool ok = overlay && menu && verify(overlay, menu, argv[1]);
    if (overlay) PostMessageW(overlay, WM_CLOSE, 0, 0);
    DWORD result = 1;
    if (WaitForSingleObject(app.hProcess, 5000) == WAIT_OBJECT_0) GetExitCodeProcess(app.hProcess, &result);
    CloseHandle(app.hProcess);
    std::puts(ok && !result ? "PASS clean exit" : "FAIL Windows smoke test");
    return ok && !result ? 0 : 1;
}
