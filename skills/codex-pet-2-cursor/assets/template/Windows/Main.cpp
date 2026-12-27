#include "Controls.h"
#include <shellapi.h>
#include <shellscalingapi.h>
#include <wtsapi32.h>
#include <mmsystem.h>
#include <windowsx.h>
#include <mmdeviceapi.h>
#include <endpointvolume.h>
#include <wrl/client.h>
#include <chrono>
#include <thread>

namespace elsa {
constexpr wchar_t overlayClass[] = L"ElsaCursor.Overlay";
constexpr wchar_t controlsClass[] = L"ElsaCursor.Controls";
constexpr wchar_t key[] = L"Software\\ElsaCursor";
constexpr UINT trayMessage = WM_APP + 1, reopenMessage = WM_APP + 2, volumeMessage = WM_APP + 3;
constexpr UINT_PTR timerID = 1;

double seconds() {
    return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count();
}

DWORD readSetting(const wchar_t* name, DWORD fallback) {
    DWORD value = 0, size = sizeof(value);
    return RegGetValueW(HKEY_CURRENT_USER, key, name, RRF_RT_REG_DWORD, nullptr, &value, &size)
        == ERROR_SUCCESS ? value : fallback;
}

void writeSetting(const wchar_t* name, DWORD value) {
    RegSetKeyValueW(HKEY_CURRENT_USER, key, name, REG_DWORD, &value, sizeof(value));
}

float monitorScale(HMONITOR monitor) {
    UINT x = 96, y = 96;
    if (FAILED(GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &x, &y)) || !x) return 1;
    return x / 96.f;
}

bool overButton(POINT p, float scale) {
    HWND child = WindowFromPoint(p), window = GetAncestor(child, GA_ROOT);
    if (!window || !IsWindowEnabled(window) || !IsWindowEnabled(child)) return false;
    wchar_t name[48]{};
    if (GetClassNameW(child, name, 48) && (!lstrcmpiW(name, L"Button") || !lstrcmpiW(name, L"SysLink") ||
        !lstrcmpiW(name, L"ToolbarWindow32"))) return true;
    DWORD_PTR hit = 0;
    if (!SendMessageTimeoutW(window, WM_NCHITTEST, 0, MAKELPARAM(p.x, p.y),
                             SMTO_ABORTIFHUNG | SMTO_BLOCK, 10, &hit)) return false;
    if (hit == HTCLOSE || hit == HTMINBUTTON || hit == HTMAXBUTTON || hit == HTHELP) return true;
    // Some apps draw their own caption buttons inside the client area.
    if ((hit != HTCLIENT && hit != HTCAPTION) || !(GetWindowLongPtrW(window, GWL_STYLE) & WS_SYSMENU))
        return false;
    RECT r{};
    if (!GetWindowRect(window, &r) || !PtInRect(&r, p) || p.y - r.top > 32 * scale) return false;
    auto style = GetWindowLongPtrW(window, GWL_STYLE);
    float dx = (r.right - p.x) / scale;
    return dx <= 46 || (dx <= 92 ? style & WS_MAXIMIZEBOX : dx <= 138 && (style & WS_MINIMIZEBOX));
}

// Endpoint activation can block during a device switch. Keep COM off the window thread.
void observeVolume(HWND window, HANDLE stop) {
    if (FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED))) return;
    using Microsoft::WRL::ComPtr;
    ComPtr<IMMDeviceEnumerator> devices;
    ComPtr<IAudioEndpointVolume> volume;
    CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_INPROC_SERVER,
                     __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(devices.GetAddressOf()));
    double rebind = 0;
    int previous = -1;
    while (devices && WaitForSingleObject(stop, 160) == WAIT_TIMEOUT) {
        if (!IsWindowVisible(window)) {
            previous = -1;
            continue;
        }
        if (seconds() >= rebind) {
            rebind = seconds() + 4;
            volume.Reset();
            ComPtr<IMMDevice> endpoint;
            if (SUCCEEDED(devices->GetDefaultAudioEndpoint(eRender, eConsole, &endpoint)))
                endpoint->Activate(__uuidof(IAudioEndpointVolume), CLSCTX_INPROC_SERVER, nullptr,
                                   reinterpret_cast<void**>(volume.GetAddressOf()));
        }
        if (!volume) { previous = -1; continue; }
        BOOL mute = FALSE;
        float level = 0;
        if (FAILED(volume->GetMute(&mute)) || FAILED(volume->GetMasterVolumeLevelScalar(&level))) continue;
        int current = mute ? 0 : int(lround(level * 1000));
        if (previous >= 0 && previous != current) PostMessageW(window, volumeMessage, WPARAM(current), 0);
        previous = current;
    }
    volume.Reset();
    devices.Reset();
    CoUninitialize();
}

class App {
    HWND overlay = nullptr;
    NOTIFYICONDATAW tray{};
    UINT taskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
    Artwork art;
    Surface surface;
    Controls controls;
    Settings settings;
    bool paused = false, suspended = false, locked = false, preview = false, listening = false, reduced = false;
    ElsaChase chase{};
    ElsaRoutine routine{};
    ElsaPoint lastMouse{};
    ElsaShake shake{};
    bool pressing = false, dragging = false;
    double nextCheck = 0;
    bool haveMouse = false;
    double lastTick = 0, lastMeow = -10;
    UINT interval = 0;
    HMONITOR monitor = nullptr;
    ElsaBounds area{};
    float scale = 1;
    POINT lastClick{};
    ULONGLONG lastClickTime = 0;

    bool active() const { return !suspended && !locked && (preview || !paused); }

    bool updateTray(DWORD operation) {
        tray.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
        lstrcpyW(tray.szTip, paused ? L"Elsa Cursor · Right-click to resume" : L"Elsa Cursor · Right-click to pause");
        return Shell_NotifyIconW(operation, &tray);
    }

    void timer(UINT ms) {
        if (interval == ms) return;
        if (interval) KillTimer(overlay, timerID);
        interval = ms;
        if (ms) SetTimer(overlay, timerID, ms, nullptr);
    }

    void listen(bool enable) {
        if (enable == listening) return;
        RAWINPUTDEVICE mouse{1, 2, DWORD(enable ? RIDEV_INPUTSINK : RIDEV_REMOVE), enable ? overlay : nullptr};
        if (RegisterRawInputDevices(&mouse, 1, sizeof(mouse))) listening = enable;
    }

    void restart() {
        timer(0);
        listen(active() && !preview);
        shake = {};
        dragging = pressing = false;
        nextCheck = 0;
        if (preview || !active()) ShowWindow(overlay, SW_HIDE);
        if (!active()) return;
        chase = {};
        monitor = nullptr;
        haveMouse = false;
        lastClickTime = 0;
        BOOL animations = TRUE;
        SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &animations, 0);
        reduced = !animations;
        lastTick = seconds();
        elsaRespond(&routine, ElsaActionPaw, lastTick);
        tick();
    }

    void meow() {
        if (!settings.sound || seconds() - lastMeow < 2) return;
        lastMeow = seconds();
        PlaySoundW(MAKEINTRESOURCEW(ID_MEOW), GetModuleHandleW(nullptr),
                   SND_RESOURCE | SND_ASYNC | SND_NODEFAULT);
    }

    void checkSystem(double now) {
        if (now < nextCheck) return;
        nextCheck = now + .16;
        bool available = !pressing && !dragging && !chase.tap.active;
        CURSORINFO cursor{};
        cursor.cbSize = sizeof(cursor);
        if (available && GetCursorInfo(&cursor) && (cursor.hCursor == LoadCursorW(nullptr, IDC_WAIT) ||
            cursor.hCursor == LoadCursorW(nullptr, IDC_APPSTARTING)) &&
            (routine.action == ElsaActionLoad || routine.until <= now)) {
            elsaPulse(&routine, ElsaActionLoad, now, 0);
            routine.until = now + .48;
        }
    }

    void play(ElsaAction action) {
        if (!active() || (dragging && action != ElsaActionYarn)) return;
        chase.tap.active = false;
        if (action == ElsaActionUp || action == ElsaActionDown) elsaPulse(&routine, action, seconds(), 1);
        else elsaRespond(&routine, action, seconds());
        if (action == ElsaActionJump || action == ElsaActionVolume || (preview && action == ElsaActionPaw)) meow();
        tick();
    }

    void pointerButton(USHORT flags, SHORT wheel) {
        if (flags & RI_MOUSE_LEFT_BUTTON_DOWN) {
            POINT p{};
            if (!GetCursorPos(&p)) return;
            ULONGLONG now = GetTickCount64();
            bool twice = lastClickTime && now - lastClickTime <= GetDoubleClickTime()
                && abs(p.x - lastClick.x) <= GetSystemMetrics(SM_CXDOUBLECLK) / 2
                && abs(p.y - lastClick.y) <= GetSystemMetrics(SM_CYDOUBLECLK) / 2;
            lastClickTime = twice ? 0 : now;
            lastClick = p;
            pressing = true;
            if (twice && !elsaNearTap(&chase, {p.x / scale, -p.y / scale})) play(ElsaActionJump);
            else tick(&p);
        } else if (flags & RI_MOUSE_LEFT_BUTTON_UP) {
            pressing = false;
            if (dragging) { dragging = false; play(ElsaActionRelease); return; }
            elsaRelease(&chase, seconds());
            if (chase.tap.active) tick();
        } else if (flags & RI_MOUSE_RIGHT_BUTTON_DOWN) {
            play(ElsaActionRight);
        } else if (flags & RI_MOUSE_MIDDLE_BUTTON_DOWN) {
            play(ElsaActionBothPaws);
        } else if (!dragging && wheel && (flags & (RI_MOUSE_WHEEL | RI_MOUSE_HWHEEL))) {
            play(wheel > 0 ? ElsaActionUp : ElsaActionDown);
        } else if (interval > 16) {
            tick();
        }
    }

    void tick(const POINT* click = nullptr) {
        if (!active()) return;
        double now = seconds(), dt = now - lastTick;
        lastTick = now;
        POINT mouse{};
        if (click) mouse = *click;
        else if (!GetCursorPos(&mouse)) {
            ShowWindow(overlay, SW_HIDE);
            timer(250);
            return;
        }
        double h = settings.height;
        ElsaPoint pointer;
        if (preview) {
            ScreenToClient(controls.window, &mouse);
            RECT r = controls.previewRect();
            bool hovering = PtInRect(&r, mouse);
            h = h * 0.5 + 28;
            double ground = 128 * 0.14 - h * 0.04 - 1;
            pointer = hovering ? ElsaPoint{(mouse.x - r.left) / controls.scale, (r.bottom - mouse.y) / controls.scale}
                               : ElsaPoint{164, ground + h};
            double edge = elsaSpan(h, settings.count()) / 2 + 14;
            ElsaPoint target{std::clamp(pointer.x, edge, 328 - edge), ground + h / 2};
            elsaMove(&chase, target, h, dt, reduced);
            if (dragging) routine.until = now + .2;
        } else {
            HMONITOR current = MonitorFromPoint(mouse, MONITOR_DEFAULTTONEAREST);
            if (monitor != current || !monitor) {
                MONITORINFO info{};
                info.cbSize = sizeof(info);
                if (!GetMonitorInfoW(current, &info)) { timer(250); return; }
                monitor = current;
                scale = monitorScale(current);
                const RECT& r = info.rcWork;
                area = {r.left / scale, -r.bottom / scale, r.right / scale, -r.top / scale};
                chase = {};
                shake = {};
                if (haveMouse) elsaMoved(&routine, now);
            }
            pointer = {mouse.x / scale, -mouse.y / scale};
            bool down = click || (GetAsyncKeyState(VK_LBUTTON) & 0x8000);
            if (!down) {
                pressing = false;
                elsaRelease(&chase, now);
                if (dragging) { dragging = false; elsaRespond(&routine, ElsaActionRelease, now); }
            }
            if (down && pressing && !dragging && hypot(mouse.x-lastClick.x, mouse.y-lastClick.y) >= 6*scale) {
                chase.tap.active = false;
                lastClickTime = 0;
                dragging = true;
                elsaRespond(&routine, ElsaActionYarn, now);
            }
            checkSystem(now);
            auto shakeAction = elsaShakeStep(&shake, pointer, now, down || dragging);
            if (dragging) {
                routine.until = now + .2;
            } else if (shakeAction != ElsaActionNone) {
                chase.tap.active = false;
                elsaRespond(&routine, shakeAction, now);
            } else if (click || (!down && (routine.until < now || routine.action == ElsaActionPaw ||
                                   routine.action == ElsaActionWake) &&
                                   elsaProbeTarget(&chase, pointer))) {
                if (elsaNearTap(&chase, pointer) || overButton(mouse, scale)) {
                    elsaReach(&chase, pointer, area, h, settings.count(), settings.mode == Real, now, click != nullptr, reduced);
                    elsaRespond(&routine, ElsaActionNone, now);
                } else if (click) {
                    chase.tap.active = false;
                    elsaRespond(&routine, ElsaActionLeft, now);
                }
            }
            if (!elsaTouchStep(&chase, pointer, now, h, reduced))
                elsaFollow(&chase, pointer, area, h, settings.count(), dt, reduced);
        }
        if (!haveMouse || elsaDistance(pointer, lastMouse, 1, 1) >= 1.5) {
            if (haveMouse) elsaMoved(&routine, now);
            haveMouse = true;
            lastMouse = pointer;
        }

        if (preview && !dragging && routine.action == ElsaActionYarn && now < routine.until) {
            double t = now - routine.since;
            pointer = {164 + 102 * cos(t*2.6), 46 + 22 * sin(t*5)};
        }
        Frame frame(settings, h, chase, routine, now, pointer, reduced, preview);
        if (preview) {
            RECT r = controls.previewRect();
            controls.stage.paint(art, frame, controls.scale, float(chase.position.x), float(128 - chase.position.y),
                                 r.right - r.left, r.bottom - r.top, true);
            InvalidateRect(controls.window, &r, FALSE);
        } else {
            float cx = float(elsaSpan(h, settings.count()) / 2 + h*(dragging ? 2.1 : .29) + 3);
            int w = int(ceil(2 * cx * scale)), height = int(ceil((h * (dragging ? 5.2 : 1.58) + 8) * scale));
            float cy = height/scale - float(h*(dragging ? 2.6 : .62) + 3);
            POINT origin{lround((chase.position.x - cx) * scale), lround((-chase.position.y - cy) * scale)};
            if (chase.tap.active) {
                cx = float(chase.position.x - origin.x / scale);
                cy = float(-chase.position.y - origin.y / scale);
            }
            if (surface.paint(art, frame, scale, cx, cy, w, height, false) && surface.show(overlay, origin)) {
                if (!IsWindowVisible(overlay)) ShowWindow(overlay, SW_SHOWNOACTIVATE);
            }
        }
        bool moving = chase.chasing || now < std::max(routine.until + .1, routine.since + .6);
        timer(moving ? (reduced ? 32 : 15) : elsaResting(routine, now) ? 125 : 66);
    }

    void showControls(bool show) {
        if (show == preview) return;
        preview = show;
        HWND window = controls.window;
        if (show) {
            POINT point{};
            GetCursorPos(&point);
            HMONITOR current = MonitorFromPoint(point, MONITOR_DEFAULTTONEAREST);
            MONITORINFO info{};
            info.cbSize = sizeof(info);
            if (!GetMonitorInfoW(current, &info) || IsRectEmpty(&info.rcWork)) { preview = false; return; }
            controls.layout(monitorScale(current), point, info.rcWork);
            SetDlgItemTextW(window, Pause, controls.pauseText(paused));
            restart();
            ShowWindow(window, SW_SHOW);
            SetForegroundWindow(window);
            SetFocus(GetDlgItem(window, Pause));
        } else {
            ShowWindow(window, SW_HIDE);
            restart();
        }
    }

    void command(int id) {
        HWND window = controls.window;
        switch (id) {
        case Pause:
            paused = !paused;
            SetDlgItemTextW(window, Pause, controls.pauseText(paused));
            updateTray(NIM_MODIFY);
            restart();
            break;
        case Walk: play(ElsaActionMove); break;
        case LeftPaw: play(ElsaActionLeft); break;
        case RightPaw: play(ElsaActionRight); break;
        case BothPaws: play(ElsaActionBothPaws); break;
        case Yarn: play(ElsaActionYarn); break;
        case Loading: play(ElsaActionLoad); break;
        case Roll: play(ElsaActionUp); break;
        case Volume: play(ElsaActionVolume); break;
        case Gentle: play(ElsaActionGentle); break;
        case Dizzy: play(ElsaActionDizzy); break;
        case Stretch: play(ElsaActionStretch); break;
        case Curious: play(ElsaActionCurious); break;
        case Wave: play(ElsaActionPaw); break;
        case Jump: play(ElsaActionJump); break;
        case Groom: play(ElsaActionGroom); break;
        case Nap: play(ElsaActionNap); break;
        case PickPixel: case PickReal: case PickBoth:
            settings.mode = Mode(id - PickPixel);
            writeSetting(L"Mode", settings.mode);
            for (int button = PickPixel; button <= PickBoth; ++button)
                InvalidateRect(GetDlgItem(window, button), nullptr, TRUE);
            restart();
            break;
        case Sound:
            settings.sound = IsDlgButtonChecked(window, Sound) == BST_CHECKED;
            writeSetting(L"Sound", settings.sound);
            if (settings.sound) meow(); else PlaySoundW(nullptr, nullptr, 0);
            break;
        case Quit: PostQuitMessage(0); break;
        case IDCANCEL: showControls(false); break;
        }
    }

    LRESULT panelMessage(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
        switch (msg) {
        case WM_CLOSE: showControls(false); return 0;
        case WM_ACTIVATE:
            if (LOWORD(wp) == WA_INACTIVE && preview) showControls(false);
            break;
        case WM_COMMAND: command(LOWORD(wp)); return 0;
        case WM_HSCROLL:
            settings.height = std::clamp(controls.size(), 36, 96);
            if (LOWORD(wp) != TB_THUMBTRACK) writeSetting(L"Height", settings.height);
            InvalidateRect(hwnd, nullptr, FALSE);
            tick();
            return 0;
        case WM_ERASEBKGND: return 1;
        case WM_CTLCOLORSTATIC: case WM_CTLCOLORBTN:
            return reinterpret_cast<LRESULT>(controls.brush(reinterpret_cast<HDC>(wp)));
        case WM_DRAWITEM:
            controls.button(*reinterpret_cast<DRAWITEMSTRUCT*>(lp), settings, art);
            return TRUE;
        case WM_PAINT: {
            PAINTSTRUCT ps;
            HDC dc = BeginPaint(hwnd, &ps);
            controls.paint(dc, tray.hIcon, settings);
            EndPaint(hwnd, &ps);
            return 0;
        }
        case WM_MOUSEMOVE:
            if (pressing && !dragging && (wp & MK_LBUTTON) &&
                hypot(GET_X_LPARAM(lp)-lastClick.x, GET_Y_LPARAM(lp)-lastClick.y) >= 6*controls.scale) {
                dragging = true;
                play(ElsaActionYarn);
            } else if (interval > 16) tick();
            break;
        case WM_LBUTTONDOWN: case WM_LBUTTONDBLCLK: case WM_MBUTTONDOWN: case WM_RBUTTONDOWN: {
            RECT r = controls.previewRect();
            if (PtInRect(&r, {GET_X_LPARAM(lp), GET_Y_LPARAM(lp)})) {
                if (msg == WM_LBUTTONDOWN) {
                    SetCapture(hwnd);
                    pressing = true;
                    lastClick = {GET_X_LPARAM(lp), GET_Y_LPARAM(lp)};
                }
                play(msg == WM_RBUTTONDOWN ? ElsaActionRight : msg == WM_MBUTTONDOWN ? ElsaActionBothPaws :
                     msg == WM_LBUTTONDOWN ? ElsaActionLeft : ElsaActionJump);
            }
            return 0;
        }
        case WM_LBUTTONUP: case WM_CAPTURECHANGED:
            pressing = false;
            if (msg == WM_LBUTTONUP && GetCapture() == hwnd) ReleaseCapture();
            if (dragging) { dragging = false; play(ElsaActionRelease); }
            return 0;
        case WM_MOUSEWHEEL: case WM_MOUSEHWHEEL: play(GET_WHEEL_DELTA_WPARAM(wp) > 0 ? ElsaActionUp : ElsaActionDown); return 0;
        }
        return DefWindowProcW(hwnd, msg, wp, lp);
    }

    LRESULT message(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
        if (hwnd == controls.window) return panelMessage(hwnd, msg, wp, lp);
        if (msg == taskbarCreated && tray.hWnd) { updateTray(NIM_ADD); return 0; }
        switch (msg) {
        case WM_NCHITTEST: return HTTRANSPARENT;
        case WM_MOUSEACTIVATE: return MA_NOACTIVATE;
        case WM_CLOSE: PostQuitMessage(0); return 0;
        case WM_TIMER: if (wp == timerID) tick(); return 0;
        case WM_DPICHANGED: monitor = nullptr; return 0;
        case WM_DISPLAYCHANGE: case WM_SETTINGCHANGE:
            if (overlay && controls.window) {
                if (preview) showControls(false);
                else restart();
            }
            break;
        case WM_POWERBROADCAST:
            if (wp == PBT_APMSUSPEND || wp == PBT_APMRESUMEAUTOMATIC || wp == PBT_APMRESUMESUSPEND) {
                suspended = wp == PBT_APMSUSPEND;
                restart();
            }
            return TRUE;
        case WM_WTSSESSION_CHANGE:
            if (wp == WTS_SESSION_LOCK || wp == WTS_SESSION_UNLOCK) {
                locked = wp == WTS_SESSION_LOCK;
                restart();
            }
            break;
        case WM_INPUT: {
            RAWINPUT input{};
            UINT bytes = sizeof(input);
            if (active() && !preview &&
                GetRawInputData(reinterpret_cast<HRAWINPUT>(lp), RID_INPUT, &input, &bytes, sizeof(RAWINPUTHEADER)) == sizeof(input)
                && input.header.dwType == RIM_TYPEMOUSE) {
                pointerButton(input.data.mouse.usButtonFlags, SHORT(input.data.mouse.usButtonData));
            }
            break;
        }
        case volumeMessage:
            if (active() && !preview && !pressing && !dragging && !chase.tap.active && wp <= 1000) {
                elsaPulse(&routine, ElsaActionVolume, seconds(), double(wp) / 1000);
                if (wp > 0) meow();
                tick();
            }
            return 0;
        case reopenMessage: showControls(true); return 0;
        case trayMessage:
            if (lp == WM_LBUTTONUP || lp == NIN_SELECT || lp == NIN_KEYSELECT) showControls(!preview);
            else if (lp == WM_RBUTTONUP) command(Pause);
            return 0;
        }
        return DefWindowProcW(hwnd, msg, wp, lp);
    }

    static LRESULT CALLBACK dispatch(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
        if (msg == WM_NCCREATE) {
            auto create = reinterpret_cast<CREATESTRUCTW*>(lp);
            SetWindowLongPtrW(hwnd, GWLP_USERDATA, LONG_PTR(create->lpCreateParams));
        }
        auto app = reinterpret_cast<App*>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
        return app ? app->message(hwnd, msg, wp, lp) : DefWindowProcW(hwnd, msg, wp, lp);
    }

public:
    int run(HINSTANCE instance) {
        auto mode = readSetting(L"Mode", 0);
        settings.mode = mode <= Both ? Mode(mode) : Pixel;
        settings.height = int(std::clamp(readSetting(L"Height", 64), DWORD(36), DWORD(96)));
        settings.sound = readSetting(L"Sound", 0) == 1;
        if (!art.load()) return 1;

        INITCOMMONCONTROLSEX init{sizeof(init), ICC_BAR_CLASSES};
        InitCommonControlsEx(&init);
        WNDCLASSW wc{};
        wc.lpfnWndProc = dispatch;
        wc.hInstance = instance;
        wc.hIcon = LoadIconW(instance, MAKEINTRESOURCEW(ID_ICON));
        wc.lpszClassName = overlayClass;
        if (!RegisterClassW(&wc)) return 1;
        wc.style = CS_DBLCLKS | CS_DROPSHADOW;
        wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
        wc.lpszClassName = controlsClass;
        if (!RegisterClassW(&wc)) return 1;
        DWORD style = WS_EX_TOOLWINDOW | WS_EX_TOPMOST;
        overlay = CreateWindowExW(style | WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE,
                                  overlayClass, L"Elsa", WS_POPUP, 0, 0, 1, 1, nullptr, nullptr, instance, this);
        if (!overlay) return 1;
        HWND popup = CreateWindowExW(style, controlsClass, L"Elsa Cursor", WS_POPUP | WS_CLIPCHILDREN,
                                      0, 0, 1, 1, nullptr, nullptr, instance, this);
        if (!popup || !controls.init(popup, settings)) return 1;

        tray.cbSize = sizeof(tray);
        tray.hWnd = overlay;
        tray.hIcon = wc.hIcon;
        tray.uID = 1;
        tray.uCallbackMessage = trayMessage;
        if (!updateTray(NIM_ADD)) return 1;
        WTSRegisterSessionNotification(overlay, NOTIFY_FOR_THIS_SESSION);
        restart();
        HANDLE stop = CreateEventW(nullptr, TRUE, FALSE, nullptr);
        std::thread audio;
        if (stop) audio = std::thread(observeVolume, overlay, stop);
        MSG msg{};
        while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
            if (preview) {
                if (msg.message == WM_KEYDOWN && msg.wParam == VK_ESCAPE) { showControls(false); continue; }
                if (IsDialogMessageW(popup, &msg)) continue;
            }
            TranslateMessage(&msg);
            DispatchMessageW(&msg);
        }
        suspended = true;
        restart();
        if (stop) {
            SetEvent(stop);
            audio.join();
            CloseHandle(stop);
        }
        WTSUnRegisterSessionNotification(overlay);
        updateTray(NIM_DELETE);
        DestroyWindow(popup);
        DestroyWindow(overlay);
        return 0;
    }
};
} // namespace elsa

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR, int) {
    if (HWND running = FindWindowW(elsa::overlayClass, nullptr)) {
        DWORD owner = 0;
        if (GetWindowThreadProcessId(running, &owner)) AllowSetForegroundWindow(owner);
        PostMessageW(running, elsa::reopenMessage, 0, 0);
        return 0;
    }
    Gdiplus::GdiplusStartupInput input;
    ULONG_PTR token = 0;
    if (Gdiplus::GdiplusStartup(&token, &input, nullptr) != Gdiplus::Ok) return 1;
    int result = elsa::App().run(instance);
    Gdiplus::GdiplusShutdown(token);
    if (result) MessageBoxW(nullptr, L"Elsa Cursor를 시작할 수 없습니다. 앱 파일과 작업 표시줄을 확인해 주세요.",
                            L"Elsa Cursor", MB_ICONERROR);
    return result;
}
