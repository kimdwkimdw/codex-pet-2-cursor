#pragma once
#include "Artwork.h"
#include <commctrl.h>
#include <cwchar>

namespace elsa {
enum ControlID { Pause = 201, Walk, LeftPaw, RightPaw, BothPaws, Yarn, Loading, Roll, Volume,
                 Gentle, Dizzy, Nap, Stretch, Wave, Jump, Groom, Curious, PickPixel, PickReal, PickBoth, SizeSlider, Sound, Quit };

struct Control {
    int id;
    const wchar_t *text, *english;
    int x, y, w, h;
};

static constexpr Control controls[] = {
    {Pause, L"일시 정지", L"Pause", 254, 14, 90, 30},
    {Walk, L"걷기", L"Walk", 16, 194, 76, 32}, {LeftPaw, L"왼발", L"Left", 100, 194, 76, 32},
    {RightPaw, L"오른발", L"Right", 184, 194, 76, 32}, {BothPaws, L"양발", L"Middle", 268, 194, 76, 32},
    {Yarn, L"실뭉치", L"Yarn", 16, 231, 76, 32}, {Loading, L"로딩", L"Load", 100, 231, 76, 32},
    {Roll, L"구르기", L"Roll", 184, 231, 76, 32}, {Volume, L"야옹", L"Meow", 268, 231, 76, 32},
    {Gentle, L"골골", L"Purr", 16, 268, 76, 32}, {Dizzy, L"어질", L"Dizzy", 100, 268, 76, 32},
    {Nap, L"낮잠", L"Nap", 184, 268, 76, 32}, {Stretch, L"기지개", L"Stretch", 268, 268, 76, 32},
    {Wave, L"인사", L"Wave", 16, 305, 76, 32}, {Jump, L"점프", L"Jump", 100, 305, 76, 32},
    {Groom, L"그루밍", L"Groom", 184, 305, 76, 32}, {Curious, L"갸웃", L"Curious", 268, 305, 76, 32},
    {PickPixel, L"픽셀", L"Pixel", 16, 351, 104, 52}, {PickReal, L"리얼", L"Real", 128, 351, 104, 52},
    {PickBoth, L"함께", L"Both", 240, 351, 104, 52},
    {SizeSlider, L"고양이 크기", L"Cat size", 69, 416, 214, 30},
    {Sound, L"울음소리", L"Meow", 18, 453, 126, 30},
    {Quit, L"종료", L"Quit", 290, 499, 54, 28}
};

class Controls {
    HFONT labelFont = nullptr, titleFont = nullptr, smallFont = nullptr;
    HBRUSH background = CreateSolidBrush(RGB(251, 251, 254));
    static constexpr COLORREF ink = RGB(30, 32, 58), muted = RGB(86, 88, 112), iris = RGB(78, 70, 181);

    const wchar_t* koreanFont = nullptr;

    HFONT font(int height, int weight, const wchar_t* name) const {
        return CreateFontW(-px(height), 0, 0, 0, weight, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
                           OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH, name);
    }

    void text(HDC dc, RECT rect, const wchar_t* value, HFONT f, COLORREF color, UINT alignment) const {
        auto old = SelectObject(dc, f);
        SetBkMode(dc, TRANSPARENT);
        SetTextColor(dc, color);
        DrawTextW(dc, value, -1, &rect, DT_SINGLELINE | DT_VCENTER | DT_NOPREFIX | alignment);
        SelectObject(dc, old);
    }

    RECT rect(int x, int y, int w, int h) const { return {px(x), px(y), px(x + w), px(y + h)}; }

public:
    HWND window = nullptr;
    float scale = 1;
    static constexpr int width = 360, height = 539;
    Surface stage;

    ~Controls() {
        DeleteObject(labelFont);
        DeleteObject(titleFont);
        DeleteObject(smallFont);
        DeleteObject(background);
    }

    int px(int dip) const { return int(lround(dip * scale)); }
    RECT previewRect() const { return rect(16, 56, 328, 128); }
    int size() const { return int(SendDlgItemMessageW(window, SizeSlider, TBM_GETPOS, 0, 0)); }

    const wchar_t* pauseText(bool paused) const {
        if (koreanFont) return paused ? L"다시 시작" : L"일시 정지";
        return paused ? L"Resume" : L"Pause";
    }

    bool init(HWND hwnd, const Settings& settings) {
        window = hwnd;
        HDC dc = GetDC(hwnd);
        for (auto family : {L"Malgun Gothic", L"NanumGothic", L"Noto Sans CJK KR", L"Gulim"}) {
            auto f = font(14, FW_NORMAL, family);
            auto prior = SelectObject(dc, f);
            WORD glyph = 0;
            auto n = GetGlyphIndicesW(dc, L"한", 1, &glyph, GGI_MARK_NONEXISTING_GLYPHS);
            SelectObject(dc, prior);
            DeleteObject(f);
            if (n == 1 && glyph != 0xffff) { koreanFont = family; break; }
        }
        ReleaseDC(hwnd, dc);
        for (auto& c : controls) {
            bool slider = c.id == SizeSlider;
            DWORD style = slider ? TBS_HORZ | TBS_NOTICKS : c.id == Sound ? BS_AUTOCHECKBOX : BS_OWNERDRAW;
            if (!CreateWindowExW(0, slider ? TRACKBAR_CLASSW : L"BUTTON", koreanFont ? c.text : c.english,
                                 WS_VISIBLE | WS_CHILD | WS_TABSTOP | style, 0, 0, 1, 1, hwnd,
                                 reinterpret_cast<HMENU>(INT_PTR(c.id)), GetModuleHandleW(nullptr), nullptr)) return false;
        }
        SendDlgItemMessageW(window, SizeSlider, TBM_SETRANGE, TRUE, MAKELONG(36, 96));
        SendDlgItemMessageW(window, SizeSlider, TBM_SETPOS, TRUE, settings.height);
        CheckDlgButton(window, Sound, settings.sound ? BST_CHECKED : BST_UNCHECKED);
        return true;
    }

    void layout(float dpiScale, POINT anchor, RECT work) {
        scale = std::min({dpiScale, float(work.right - work.left) / width,
                          float(work.bottom - work.top) / height});
        int w = px(width), h = px(height);
        int x = std::max(int(work.left), std::min(int(anchor.x - w / 2), int(work.right - w)));
        int y = anchor.y - h - px(10);
        if (y < work.top) y = std::min(int(anchor.y + px(10)), int(work.bottom - h));
        y = std::max(int(work.top), std::min(y, int(work.bottom - h)));
        SetWindowPos(window, HWND_TOPMOST, x, y, w, h, SWP_NOACTIVATE);
        SetWindowRgn(window, CreateRoundRectRgn(0, 0, w + 1, h + 1, px(24), px(24)), TRUE);
        HFONT prior = labelFont;
        DeleteObject(titleFont);
        DeleteObject(smallFont);
        const wchar_t* face = koreanFont ? koreanFont : L"Segoe UI";
        labelFont = font(14, FW_SEMIBOLD, face);
        titleFont = font(21, FW_BOLD, L"Segoe UI");
        smallFont = font(12, FW_NORMAL, face);
        for (auto& c : controls) {
            HWND child = GetDlgItem(window, c.id);
            SendMessageW(child, WM_SETFONT, WPARAM(labelFont), FALSE);
            MoveWindow(child, px(c.x), px(c.y), px(c.w), px(c.h), FALSE);
        }
        DeleteObject(prior);
        InvalidateRect(window, nullptr, FALSE);
    }

    HBRUSH brush(HDC dc) const {
        SetBkMode(dc, TRANSPARENT);
        SetTextColor(dc, ink);
        return background;
    }

    void button(const DRAWITEMSTRUCT& item, const Settings& settings, Artwork& art) const {
        int id = item.CtlID;
        HDC dc = item.hDC;
        RECT r = item.rcItem;
        bool mode = id >= PickPixel && id <= PickBoth;
        bool selected = id == PickPixel + int(settings.mode);
        COLORREF color = selected ? iris : ink;
        COLORREF fill = item.itemState & ODS_SELECTED ? RGB(219, 218, 244) :
                        selected ? RGB(232, 231, 255) : RGB(239, 240, 247);
        FillRect(dc, &r, background);
        HPEN pen = CreatePen(PS_SOLID, px(selected ? 2 : 1), selected ? iris : fill);
        HBRUSH brush = CreateSolidBrush(fill);
        HGDIOBJ oldPen = SelectObject(dc, pen), oldBrush = SelectObject(dc, brush);
        RoundRect(dc, r.left + 1, r.top + 1, r.right - 1, r.bottom - 1, px(15), px(15));
        SelectObject(dc, oldPen);
        SelectObject(dc, oldBrush);
        DeleteObject(pen);
        DeleteObject(brush);
        if (item.itemState & ODS_FOCUS) {
            RECT focus = r;
            InflateRect(&focus, -px(4), -px(4));
            DrawFocusRect(dc, &focus);
        }
        if (mode) {
            Graphics g(dc);
            g.ScaleTransform(scale, scale);
            if (id != PickReal) art.sprite(g, true, elsaCell(0, 0), id == PickBoth ? 23 : 30, 9, 34);
            if (id != PickPixel) art.sprite(g, false, elsaCell(0, 0), id == PickBoth ? 45 : 30, 9, 34);
            r.left += px(id == PickBoth ? 51 : 35);
        }
        wchar_t title[64]{};
        GetWindowTextW(item.hwndItem, title, 64);
        text(dc, r, title, labelFont, color, DT_CENTER);
    }

    void paint(HDC dc, HICON icon, const Settings& settings) {
        RECT r;
        GetClientRect(window, &r);
        FillRect(dc, &r, background);
        DrawIconEx(dc, px(15), px(13), icon, px(31), px(31), 0, nullptr, DI_NORMAL);
        text(dc, rect(51, 9, 195, 38), L"Elsa Cursor", titleFont, ink, DT_LEFT);
        auto preview = previewRect();
        HRGN region = CreateRoundRectRgn(preview.left, preview.top, preview.right + 1, preview.bottom + 1, px(22), px(22));
        int saved = SaveDC(dc);
        ExtSelectClipRgn(dc, region, RGN_AND);
        stage.copyTo(dc, preview.left, preview.top);
        RestoreDC(dc, saved);
        DeleteObject(region);
        text(dc, rect(18, 415, 48, 30), koreanFont ? L"크기" : L"Size", labelFont, ink, DT_LEFT);
        wchar_t sizeText[32];
        std::swprintf(sizeText, 32, L"%d DIP", settings.height);
        text(dc, rect(285, 415, 56, 30), sizeText, labelFont, muted, DT_RIGHT);
        text(dc, rect(145, 453, 196, 30), koreanFont ? L"더블 클릭 · 음량 변경" : L"Double-click or volume change", smallFont, muted, DT_RIGHT);
        auto line = rect(16, 489, 328, 1);
        FillRect(dc, &line, GetSysColorBrush(COLOR_3DLIGHT));
        text(dc, rect(18, 497, 267, 30), koreanFont ? L"드래그하면 실뭉치, 마우스를 흔들면 골골" :
             L"Drag for yarn, shake to purr", smallFont, muted, DT_LEFT);
    }
};
} // namespace elsa
