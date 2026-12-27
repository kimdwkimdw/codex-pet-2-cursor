#pragma once
#include <windows.h>
#include <objidl.h>
#include <gdiplus.h>
#include <shlwapi.h>
#include <algorithm>
#include <cstring>
#include <memory>
#include "Motion.h"
#include "Resource.h"

namespace elsa {
using namespace Gdiplus;

enum Mode { Pixel, Real, Both };
struct Settings {
    Mode mode = Pixel;
    int height = 64;
    bool sound = false;
    int count() const { return mode == Both ? 2 : 1; }
};

struct Actor {
    ElsaPose pose;
    bool pixel;
    float dx, opacity;
    ElsaPoint cursor;
};

struct Frame {
    int count;
    float height;
    Actor actors[2];

    Frame(const Settings& settings, double h, const ElsaChase& chase, ElsaRoutine routine,
          double now, ElsaPoint pointer, bool reduced, bool preview)
        : count(settings.count()), height(float(h)) {
        for (int i = 0; i < count; ++i) {
            double x = elsaActorX(chase.position.x, h, i, count);
            ElsaPoint delta{pointer.x - x, pointer.y - chase.position.y};
            bool pixel = settings.mode != Real && i == 0;
            ElsaPose pose = elsaActorPose(&chase, routine, pixel, now, delta, i, reduced);
            if (pose.accent == ElsaAccentYarn && count == 2 && i != (pointer.x > chase.position.x ? 1 : 0))
                pose = chase.gait.row ? chase.gait : elsaLook(delta);
            actors[i] = {pose, pixel, float(x - chase.position.x + pose.sway * h),
                         preview || chase.tap.active ? 1.f : float(elsaOpacity(delta.x, delta.y, h)),
                         {delta.x/h, delta.y/h - pose.lift}};
        }
    }
};

class Artwork {
    std::unique_ptr<Bitmap> pixel, real, reachPixel, reachReal, actionsPixel, actionsReal, rooftop;

    static std::unique_ptr<Bitmap> decode(int id) {
        HRSRC entry = FindResourceW(nullptr, MAKEINTRESOURCEW(id), RT_RCDATA);
        if (!entry) return {};
        auto bytes = static_cast<const BYTE*>(LockResource(LoadResource(nullptr, entry)));
        if (!bytes) return {};
        IStream* stream = SHCreateMemStream(bytes, SizeofResource(nullptr, entry));
        if (!stream) return {};
        std::unique_ptr<Bitmap> decoded;
        {
            Bitmap source(stream);
            if (source.GetLastStatus() == Ok) {
                int w = source.GetWidth(), h = source.GetHeight();
                decoded.reset(source.Clone(0, 0, w, h, PixelFormat32bppPARGB));
            }
        }
        stream->Release();
        return decoded;
    }

    static void accent(Graphics& g, const Actor& actor, float x, float top, float h) {
        if (actor.pose.accent == ElsaAccentNone) return;
        ElsaMark marks[ElsaInkLimit];
        int count = elsaEffects(actor.pose, actor.pixel, actor.cursor, marks);
        BYTE alpha = BYTE(actor.opacity * 255);
        for (int i = 0; i < count; ++i) {
            const auto& m = marks[i];
            float cx = x + float(m.x) * h, cy = top + (.5f - float(m.y)) * h, r = float(m.size) * h;
            Color ink((DWORD(alpha) << 24) | m.color);
            SolidBrush fill(ink);
            switch (m.shape) {
            case ElsaShapeDisk:
                g.FillEllipse(&fill, cx-r, cy-r, 2*r, 2*r);
                break;
            case ElsaShapeStroke: {
                Pen line(ink, std::max(1.f, r));
                line.SetLineCap(LineCapRound, LineCapRound, DashCapRound);
                g.DrawLine(&line, cx, cy, x + float(m.u)*h, top + (.5f - float(m.v))*h);
                break;
            }
            case ElsaShapeHeart: {
                GraphicsPath heart;
                heart.AddBezier(cx, cy+r, cx-2*r, cy-.46f*r, cx-.62f*r, cy-1.52f*r, cx, cy-.46f*r);
                heart.AddBezier(cx, cy-.46f*r, cx+.62f*r, cy-1.52f*r, cx+2*r, cy-.46f*r, cx, cy+r);
                g.FillPath(&fill, &heart);
                break;
            }
            case ElsaShapeVoice: {
                float d = .29f*h;
                g.FillEllipse(&fill, cx-.4f*h, cy-.17f*h, d, d);
                g.FillEllipse(&fill, cx+.4f*h-d, cy-.17f*h, d, d);
                g.FillRectangle(&fill, cx-.26f*h, cy-.17f*h, .52f*h, d);
                StringFormat fmt;
                fmt.SetAlignment(StringAlignmentCenter);
                fmt.SetLineAlignment(StringAlignmentCenter);
                SolidBrush text(Color(alpha, 43, 31, 79));
                for (auto name : {L"Segoe UI", L"Arial", L"DejaVu Sans", L"NanumGothic"}) {
                    FontFamily face(name);
                    if (face.GetLastStatus() != Ok) continue;
                    Font font(&face, h*.16f, FontStyleBold, UnitPixel);
                    if (font.GetLastStatus() == Ok && g.DrawString(m.size > 0 ? L"MEOW!" : L"…", -1,
                        &font, PointF(cx, cy-.065f*h), &fmt, &text) == Ok) break;
                }
                break;
            }
            }
        }
    }

public:
    bool load() {
        pixel = decode(ID_PIXEL);
        real = decode(ID_REAL);
        reachPixel = decode(ID_REACH_PIXEL);
        reachReal = decode(ID_REACH_REAL);
        actionsPixel = decode(ID_ACTIONS_PIXEL);
        actionsReal = decode(ID_ACTIONS_REAL);
        for (Bitmap* sheet : {actionsPixel.get(), actionsReal.get()}) {
            if (!sheet || sheet->GetWidth() != 1536 || sheet->GetHeight() != 1664) return false;
        }
        rooftop = decode(ID_ROOFTOP);
        for (Bitmap* sheet : {pixel.get(), real.get()}) {
            if (!sheet || sheet->GetWidth() != 1536 || sheet->GetHeight() != 2288) return false;
        }
        for (Bitmap* sheet : {reachPixel.get(), reachReal.get()}) {
            if (!sheet || sheet->GetWidth() != 1254 || sheet->GetHeight() != 1254) return false;
        }
        return rooftop && rooftop->GetWidth() && rooftop->GetHeight();
    }

    void sprite(Graphics& g, bool isPixel, ElsaPose pose, float x, float top, float h, float opacity = 1) {
        auto state = g.Save();
        g.TranslateTransform(x, top);
        if (pose.mirrored) g.ScaleTransform(-1.f, 1.f);
        g.SetInterpolationMode(isPixel && h >= 96 ? InterpolationModeNearestNeighbor : InterpolationModeBilinear);
        g.SetPixelOffsetMode(PixelOffsetModeHalf);
        float w = h * 192 / 208;
        ImageAttributes attrs;
        if (opacity < 1) {
            ColorMatrix fade{};
            for (int i = 0; i < 5; ++i) fade.m[i][i] = i == 3 ? opacity : 1;
            attrs.SetColorMatrix(&fade);
        }
        auto source = pose.row >= ElsaExtraRow ? (isPixel ? actionsPixel.get() : actionsReal.get())
                    : pose.row == ElsaReachRow ? (isPixel ? reachPixel.get() : reachReal.get())
                                               : (isPixel ? pixel.get() : real.get());
        auto crop = elsaCrop(pose, isPixel);
        g.DrawImage(source, RectF(-w / 2, 0, w, h),
                    REAL(crop.x), REAL(crop.y), REAL(crop.width), REAL(crop.height), UnitPixel,
                    opacity < 1 ? &attrs : nullptr);
        g.Restore(state);
    }

    bool backdrop(BYTE* pixels, int w, int h) {
        Bitmap target(w, h, w * 4, PixelFormat32bppPARGB, pixels);
        Graphics g(&target);
        g.SetCompositingMode(CompositingModeSourceCopy);
        g.SetInterpolationMode(InterpolationModeHighQualityBilinear);
        return g.DrawImage(rooftop.get(), 0, 0, w, h) == Ok;
    }

    void draw(Graphics& g, const Frame& frame, float centerX, float centerY, float scale) {
        g.SetSmoothingMode(SmoothingModeAntiAlias);
        g.ScaleTransform(scale, scale);
        float h = frame.height;
        for (int i = 0; i < frame.count; ++i) {
            auto& actor = frame.actors[i];
            float x = centerX + actor.dx, ground = centerY + h / 2;
            float top = ground - h * float(1.0 - elsaBaseline(actor.pose, actor.pixel) + actor.pose.lift);
            float radius = h * (0.31f - float(actor.pose.lift) * 0.36f);
            SolidBrush shadow(Color(BYTE(53 * actor.opacity), 15, 14, 32));
            g.FillEllipse(&shadow, x - radius, ground - h * 0.064f, radius * 2, h * 0.064f);
            if (actor.pose.accent == ElsaAccentSleep) {
                SolidBrush mat(Color(BYTE(242 * actor.opacity), 242, 170, 66));
                g.FillEllipse(&mat, x - h*.48f, ground - h*.12f, h*.96f, h*.145f);
            }
            sprite(g, actor.pixel, actor.pose, x, top, h, actor.opacity);
            accent(g, actor, x, top, h);
        }
    }
};

// UpdateLayeredWindow requires a top-down, premultiplied BGRA surface.
class Surface {
    HDC dc = CreateCompatibleDC(nullptr);
    HBITMAP bitmap = nullptr;
    HGDIOBJ original = nullptr;
    void* pixels = nullptr;
    std::unique_ptr<BYTE[]> background;
    SIZE size{};

    bool resize(int w, int h) {
        if (!dc || w <= 0 || h <= 0) return false;
        if (w == size.cx && h == size.cy) return true;
        BITMAPINFO info{};
        info.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
        info.bmiHeader.biWidth = w;
        info.bmiHeader.biHeight = -h;
        info.bmiHeader.biPlanes = 1;
        info.bmiHeader.biBitCount = 32;
        void* data = nullptr;
        auto next = CreateDIBSection(dc, &info, DIB_RGB_COLORS, &data, nullptr, 0);
        if (!next) return false;
        auto prior = SelectObject(dc, next);
        if (!prior) { DeleteObject(next); return false; }
        if (!original) original = prior;
        if (bitmap) DeleteObject(bitmap);
        bitmap = next;
        pixels = data;
        background.reset();
        size = {w, h};
        return true;
    }

public:
    ~Surface() {
        if (original) SelectObject(dc, original);
        if (bitmap) DeleteObject(bitmap);
        if (dc) DeleteDC(dc);
    }

    bool paint(Artwork& art, const Frame& frame, float scale, float cx, float cy, int w, int h, bool preview) {
        if (!resize(w, h)) return false;
        size_t bytes = size_t(w) * h * 4;
        if (preview) {
            // Resample the rooftop only when the preview's physical size changes.
            if (!background) {
                auto buffer = std::make_unique<BYTE[]>(bytes);
                if (!art.backdrop(buffer.get(), w, h)) return false;
                background = std::move(buffer);
            }
            std::memcpy(pixels, background.get(), bytes);
        } else {
            std::memset(pixels, 0, bytes);
        }
        Bitmap target(w, h, w * 4, PixelFormat32bppPARGB, static_cast<BYTE*>(pixels));
        Graphics g(&target);
        art.draw(g, frame, cx, cy, scale);
        return g.GetLastStatus() == Ok;
    }

    bool show(HWND window, POINT origin) {
        POINT zero{};
        BLENDFUNCTION blend{AC_SRC_OVER, 0, 255, AC_SRC_ALPHA};
        return UpdateLayeredWindow(window, nullptr, &origin, &size, dc, &zero, 0, &blend, ULW_ALPHA);
    }

    void copyTo(HDC dest, int x, int y) {
        if (bitmap) BitBlt(dest, x, y, size.cx, size.cy, dc, 0, 0, SRCCOPY);
    }
};
} // namespace elsa
