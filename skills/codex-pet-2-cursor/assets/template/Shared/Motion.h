#pragma once
#include <math.h>
#include <stdbool.h>
#include <stdint.h>

// All coordinates are logical points, with +Y up. Only the Windows boundary flips Y.
typedef struct { double x, y; } ElsaPoint;
typedef struct { double left, bottom, right, top; } ElsaBounds;
typedef enum __attribute__((enum_extensibility(closed))) {
    ElsaActionNone, ElsaActionPaw, ElsaActionJump, ElsaActionCurious,
    ElsaActionGroom, ElsaActionNap, ElsaActionUp, ElsaActionDown,
    ElsaActionLeft, ElsaActionRight, ElsaActionBothPaws, ElsaActionYarn, ElsaActionRelease,
    ElsaActionLoad, ElsaActionVolume, ElsaActionGentle, ElsaActionDizzy, ElsaActionWake,
    ElsaActionStretch, ElsaActionMove
} ElsaAction;
typedef enum __attribute__((enum_extensibility(closed))) {
    ElsaAccentNone, ElsaAccentHeart, ElsaAccentSleep, ElsaAccentTap,
    ElsaAccentLoad, ElsaAccentYarn, ElsaAccentVoice, ElsaAccentStars
} ElsaAccent;
typedef struct {
    intptr_t row, column;
    bool mirrored;
    double lift;
    ElsaAccent accent;
    double sway, phase, level;
} ElsaPose;
typedef struct { double since, until, level; ElsaAction action; } ElsaRoutine;
enum { ElsaReachRow = 11, ElsaExtraRow = 12 };
typedef enum __attribute__((enum_extensibility(closed))) {
    ElsaAimHigh, ElsaAimSide, ElsaAimLow
} ElsaAim;
typedef struct { int x, y, width, height; } ElsaCrop;
typedef struct {
    ElsaPoint point, from, contact;
    double start, hit, release;
    intptr_t actor, frame;
    bool active, mirrored, impact;
    ElsaAim aim;
} ElsaTap;
typedef struct {
    ElsaPoint position, previous, velocity;
    ElsaPose gait;
    double stride, stillFor;
    int heading;
    bool placed, facingLeft, chasing, checked;
    ElsaTap tap;
} ElsaChase;

static inline ElsaPose elsaCell(intptr_t row, intptr_t column) {
    ElsaPose p = {row, column, false, 0, ElsaAccentNone, 0, 0, 0};
    return p;
}

static inline ElsaCrop elsaCrop(ElsaPose p, bool pixel) {
    int i = (int)p.column;
    if (p.row == ElsaReachRow) {
        ElsaCrop cell = pixel ? (ElsaCrop){54, 52, 504, 546} : (ElsaCrop){24, 0, 576, 624};
        cell.x += (i % 2) * 627;
        cell.y += (i / 2) * 627;
        return cell;
    }
    int row = (int)p.row;
    if (row >= ElsaExtraRow) row -= ElsaExtraRow;
    return (ElsaCrop){i * 192, row * 208, 192, 208};
}

// Center of the pink pad in the pressed cell, in units of sprite height.
static inline ElsaPoint elsaPad(bool pixel, bool mirrored) {
    ElsaCrop r = elsaCrop(elsaCell(ElsaReachRow, 3), pixel);
    double x = ((pixel ? 772 : 726) - r.x - r.width * 0.5) / r.height;
    double y = (r.y + r.height * 0.5 - (pixel ? 774 : 714)) / r.height;
    return (ElsaPoint){mirrored ? -x : x, y};
}

static inline ElsaPose elsaLook(ElsaPoint delta) {
    // Codex Pet v2 starts at noon and proceeds clockwise in 22.5° increments.
    int direction = (16 + (int)round(atan2(delta.x, delta.y) * 8 / 3.141592653589793)) % 16;
    return elsaCell(9 + direction / 8, direction % 8);
}

static inline double elsaEase(double f) {
    double u = fmin(1, fmax(0, f));
    return u * u * (3 - 2 * u);
}

static inline ElsaPose elsaExtra(int index) {
    return elsaCell(ElsaExtraRow + index / 8, index % 8);
}

static inline double elsaDuration(ElsaAction a) {
    switch (a) {
    case ElsaActionLeft: case ElsaActionRight: case ElsaActionPaw: return 0.47;
    case ElsaActionBothPaws: case ElsaActionJump: return 0.63;
    case ElsaActionUp: case ElsaActionDown: return 0.60;
    case ElsaActionMove: return 1.75;
    case ElsaActionGentle: return 1.92;
    case ElsaActionDizzy: return 2.46;
    case ElsaActionVolume: return 1.10;
    case ElsaActionLoad: return 2.6;
    case ElsaActionYarn: return 2.3;
    case ElsaActionRelease: return 0.28;
    case ElsaActionWake: return 1.04;
    case ElsaActionStretch: return 1.65;
    case ElsaActionCurious: return 1.6;
    case ElsaActionGroom: return 2.2;
    case ElsaActionNap: return 1.2;
    default: return 0;
    }
}

static inline void elsaRespond(ElsaRoutine *r, ElsaAction action, double now) {
    r->since = now;
    r->until = now + elsaDuration(action);
    r->action = action;
    r->level = 0.75;
}

// A wheel or volume stream advances one animation instead of restarting its first frame.
static inline void elsaPulse(ElsaRoutine *r, ElsaAction action, double now, double value) {
    if (action != r->action || now >= r->until) elsaRespond(r, action, now);
    double duration = elsaDuration(action);
    // Complete a revolution even if the wheel stops while the cat is upside down.
    if (action == ElsaActionUp || action == ElsaActionDown)
        r->until = r->since + ceil((now - r->since + .15) / duration) * duration;
    else r->until = now + duration;
    r->level = fmin(1, fmax(0, value));
}

static inline bool elsaResting(ElsaRoutine r, double now) {
    return now >= r.until && now - r.since >= (r.action == ElsaActionNap ? 1.2 : 16.2);
}

static inline void elsaMoved(ElsaRoutine *r, double now) {
    if (elsaResting(*r, now)) { elsaRespond(r, ElsaActionWake, now); return; }
    if (now < r->until && r->action != ElsaActionNap && r->action != ElsaActionGroom &&
        r->action != ElsaActionCurious && r->action != ElsaActionLoad) return;
    elsaRespond(r, ElsaActionNone, now);
}

static inline ElsaPose elsaSequence(int row, const char *cells, double elapsed, double step) {
    int i = 0;
    while (cells[i + 1] && (i + 1) * step <= elapsed) i++;
    return elsaCell(row, cells[i] - '0');
}

// Snapshot-only detector: count actual reversals, not distance or the number of input events.
typedef struct {
    ElsaPoint pivot, tip;
    double last, began, travel, cooldown;
    int turns;
    bool ready, gentle;
} ElsaShake;

static inline ElsaAction elsaShakeStep(ElsaShake *s, ElsaPoint point, double now, bool blocked) {
    if (blocked || !s->ready || now - s->last > 0.17 || now - s->began > 0.92 || now < s->cooldown) {
        double cooldown = s->cooldown;
        *s = (ElsaShake){point, point, now, now, 0, cooldown, 0, true, false};
        return ElsaActionNone;
    }
    double x = point.x - s->tip.x, y = point.y - s->tip.y, step = hypot(x, y);
    if (step < 5) return ElsaActionNone;
    double dx = s->tip.x - s->pivot.x, dy = s->tip.y - s->pivot.y, stroke = hypot(dx, dy);
    if (stroke >= 12 && (dx*x + dy*y) < -0.54 * stroke * step) {
        if (!s->turns) s->began = s->last;
        s->turns++;
        s->travel += fmin(stroke, 180);
        s->pivot = s->tip;
    }
    s->last = now;
    s->tip = point;
    if (s->turns >= 4 && s->travel >= 315 && s->travel / fmax(0.05, now - s->began) >= 680) {
        s->cooldown = now + 2.6;
        return ElsaActionDizzy;
    }
    if (!s->gentle && s->turns >= 4 && s->travel >= 56) {
        s->gentle = true;
        return ElsaActionGentle;
    }
    return ElsaActionNone;
}

static inline ElsaPose elsaPose(ElsaRoutine r, bool pixel, double now, ElsaPoint delta,
                                ElsaPose run, bool second, bool reduced) {
    const double delay = second ? 0.085 : 0;
    const double t = fmax(0, now - r.since - delay);
    const double tau = 6.283185307179586;
    if (second && t == 0 && r.action != ElsaActionNone) return run.row ? run : elsaLook(delta);
    if (now < r.until + delay && r.action != ElsaActionNap) {
        double phase = fmin(1, t / fmax(0.01, elsaDuration(r.action)));
        double arc = reduced ? 0 : sin(phase * tau * 0.5);
        ElsaPose p = elsaCell(0, 0);
        switch (r.action) {
        case ElsaActionLeft: case ElsaActionRight: {
            int frame = reduced ? 6 : (int)round(7 * fmin(elsaEase(t / .15), elsaEase((.47 - t) / .24)));
            p = elsaExtra(32 + frame);
            p.mirrored = r.action == ElsaActionRight;
            p.sway = (p.mirrored ? 1 : -1) * .064 * arc;
            return p;
        }
        case ElsaActionBothPaws:
            p = elsaExtra(reduced ? 2 : (int)round(3 * fmin(elsaEase(t / .20), elsaEase((.63 - t) / .27))));
            p.lift = .135 * arc * arc;
            return p;
        case ElsaActionJump:
            p = elsaSequence(4, "0122234", t, 0.09);
            p.lift = 0.34 * arc;
            p.accent = ElsaAccentHeart;
            p.phase = reduced ? .5 : phase;
            return p;
        case ElsaActionPaw:
            p = elsaSequence(3, "12213", t, 0.094);
            p.mirrored = pixel == (delta.x > 0);
            p.sway = (delta.x > 0 ? 1 : -1) * .037 * arc;
            p.lift = .021 * arc * arc;
            return p;
        case ElsaActionMove:
            p = elsaExtra(48 + (int)(t * 12) % 8);
            p.sway = reduced ? 0 : .26 * sin(tau * phase);
            p.mirrored = phase > .25 && phase < .75;
            return p;
        case ElsaActionYarn:
            p = elsaExtra(reduced ? 7 : elsaSequence(0, "45677655", fmod(t, .8), .1).column);
            p.mirrored = delta.x < 0;
            p.accent = ElsaAccentYarn;
            p.phase = reduced ? 0 : t;
            p.lift = reduced ? 0 : .085 * fmax(0, sin((fmod(t, .8) - .115) * 11));
            return p;
        case ElsaActionRelease:
            p = elsaExtra(t < .13 ? 7 : 4);
            p.mirrored = delta.x < 0;
            return p;
        case ElsaActionLoad:
            p = elsaCell(0, (int)(t * 4) % 6);
            p.accent = ElsaAccentLoad;
            p.phase = reduced ? 0 : t;
            p.sway = reduced ? 0 : .021 * sin(tau*t*.56);
            return p;
        case ElsaActionUp: case ElsaActionDown: {
            double u = fmod(t, .6) / .6;
            if (reduced) return elsaCell(r.action == ElsaActionUp ? 9 : 10, 0);
            p = elsaExtra(16 + (int)(8*u));
            p.mirrored = r.action == ElsaActionUp;
            p.sway = (p.mirrored ? 1 : -1) * .095 * sin(tau * u);
            p.lift = .052 * sin(tau * .5 * u);
            return p;
        }
        case ElsaActionVolume: {
            double open = fmin(elsaEase(t / .28), elsaEase((r.until + delay - now) / .45));
            p = elsaExtra(8 + (r.level == 0 ? 0 : (int)round((1 + 2*r.level) * open)));
            p.accent = ElsaAccentVoice;
            p.level = r.level;
            p.phase = reduced ? .5 : open * .5;
            p.lift = reduced ? 0 : .031 * r.level * open;
            return p;
        }
        case ElsaActionGentle:
            p = elsaExtra(12 + elsaSequence(0, "0123321233210", t, .148).column);
            p.sway = reduced ? 0 : .040 * sin(phase*tau*3) * arc;
            p.accent = ElsaAccentHeart;
            p.phase = reduced ? .5 : phase;
            return p;
        case ElsaActionDizzy:
            if (t < .71 && !reduced) {
                p = elsaExtra(16 + ((int)(t / .044) % 8));
                p.sway = .079 * sin(t * 17.7);
                p.lift = .19 * sin(tau * .5 * t/.71);
            } else if (t < 2.13) {
                p = elsaExtra(t < 1.12 ? 24 : t < 1.55 ? 25 : 26);
                p.accent = ElsaAccentStars;
                p.phase = reduced ? 0 : t - .71;
            } else p = elsaExtra(27);
            return p;
        case ElsaActionWake: case ElsaActionStretch:
            if (run.row && t > .24) return run;
            p = elsaExtra(28 + (phase < .09 ? 0 : phase < .34 ? 1 : phase < .78 ? 2 : 3));
            p.mirrored = delta.x < 0;
            p.sway = (p.mirrored ? -1 : 1) * .07 * arc;
            return p;
        case ElsaActionCurious:
            p = elsaSequence(6, "123445", t, 0.26);
            p.sway = .038 * sin(tau * phase) * arc;
            return p;
        case ElsaActionGroom:
            p = elsaSequence(7, "12134545", t, 0.275);
            p.lift = .021 * pow(sin(tau * phase * 2), 2) * arc;
            return p;
        default: break;
        }
    }
    if (run.row) return run;
    double idle = r.action == ElsaActionNap ? t + 15 : t;
    if (idle < 1.6) return elsaLook(delta);
    if (idle >= 3.5 && idle < 5.3) return elsaSequence(6, "012345", idle - 3.5, 0.3);
    if (idle >= 7 && idle < 9.4) return elsaSequence(7, "01234545", idle - 7, 0.3);
    if (idle >= 11 && idle < 13.1) return elsaSequence(8, "012345", idle - 11, 0.35);
    if (idle >= 16) {
        ElsaPose p = elsaExtra(28);
        p.accent = ElsaAccentSleep;
        p.phase = reduced ? 0 : idle - 16;
        p.lift = reduced ? 0 : (1 + sin((idle - 16) * 2.4)) * 0.012;
        return p;
    }
    if (idle >= 15) return elsaSequence(5, "0123", idle - 15, 0.25);
    return elsaSequence(0, "012345", fmod(idle, 1.8), 0.3);
}

// The running and tucked poses are vertically centered in the original cells.
static inline double elsaBaseline(ElsaPose p, bool pixel) {
    if (p.row == 1 || p.row == 2) return pixel ? 0.06 : 0.18;
    if (p.row == 3 && (p.column == 1 || p.column == 2)) return pixel ? 0.04 : 0;
    if (p.row == 5 && p.column == 3) return pixel ? 0.11 : 0;
    if (p.row == 5 && p.column == 4) return pixel ? 0.21 : 0.125;
    if (p.row == 4 && p.column == 0) return 0.10;
    if (p.row == 4 && p.column == 4) return 0.065;
    return 0;
}

static inline double elsaSpan(double height, intptr_t count) {
    return height * (count == 2 ? 2.04 : 1);
}

static inline double elsaActorX(double x, double height, intptr_t index, intptr_t count) {
    return x + (index - (count - 1) / 2.0) * height * 1.04;
}

static inline double elsaOpacity(double dx, double dy, double height) {
    return fmin(1, fmax(0.2, hypot(dx, dy) / height * 2 - 0.23));
}

static inline void elsaMove(ElsaChase *c, ElsaPoint target, double height, double dt, bool reduced) {
    const double dx = target.x - c->position.x, dy = target.y - c->position.y;
    const double distance = hypot(dx, dy);
    c->chasing = c->placed && distance > 1 && !reduced;
    c->placed = true;
    c->gait = elsaCell(0, 0);
    if (!c->chasing) {
        c->position = target;
        c->velocity = (ElsaPoint){0, 0};
        return;
    }
    // Exact critically damped spring. Preserve momentum through turns at any display refresh rate.
    const double w = 23, t = fmin(.08, fmax(0, dt)), decay = exp(-w*t);
    const double ax = c->velocity.x - w*dx, ay = c->velocity.y - w*dy;
    const double sx = dx + (ax*t - dx)*decay, sy = dy + (ay*t - dy)*decay;
    c->position.x += sx;
    c->position.y += sy;
    c->velocity.x = (c->velocity.x - w*ax*t)*decay;
    c->velocity.y = (c->velocity.y - w*ay*t)*decay;
    if (fabs(sx) > .2) c->facingLeft = sx < 0;
    if (distance <= 4) return;
    // Hysteresis keeps diagonal travel from flickering between front and profile.
    if (fabs(dy) > fabs(dx) * 1.6) c->heading = dy > 0 ? 1 : -1;
    if (fabs(dy) < fabs(dx) * 1.15) c->heading = 0;
    bool running = distance > height * .56;
    c->stride += fmin(t * (running ? 19 : 12), hypot(sx, sy) / height * (running ? 6 : 10));
    int frame = (int)fmod(c->stride, 8);
    if (c->heading) c->gait = elsaExtra((c->heading > 0 ? 60 : 56) + frame % 4);
    else if (running) c->gait = elsaCell(c->facingLeft ? 2 : 1, frame);
    else {
        c->gait = elsaExtra(48 + frame);
        c->gait.mirrored = c->facingLeft;
    }
    c->gait.lift = .022 * pow(sin(c->stride * .7853981634), 2);
}

static inline ElsaPoint elsaClamp(ElsaPoint p, ElsaBounds b) {
    p.x = fmin(fmax(p.x, b.left), b.right);
    p.y = fmin(fmax(p.y, b.bottom), b.top);
    return p;
}

static inline double elsaDistance(ElsaPoint a, ElsaPoint b, double rx, double ry) {
    return hypot((a.x - b.x) / rx, (a.y - b.y) / ry);
}

// Check the window under a settled cursor once, never on every animation frame.
static inline bool elsaProbeTarget(ElsaChase *c, ElsaPoint pointer) {
    if (c->previous.x != pointer.x || c->previous.y != pointer.y) {
        c->checked = false;
        return false;
    }
    if (c->checked || c->tap.active || c->stillFor < 0.03) return false;
    c->checked = true;
    return true;
}

static inline bool elsaNearTap(const ElsaChase *c, ElsaPoint p) {
    return c->tap.active && elsaDistance(p, c->tap.point, 1, 1) <= 9;
}

static inline ElsaPoint elsaContact(bool pixel, bool mirrored, ElsaAim aim) {
    if (aim == ElsaAimHigh) return elsaPad(pixel, mirrored);
    ElsaPoint side = pixel ? (ElsaPoint){25, 117} : (ElsaPoint){25, 71};
    ElsaPoint low = pixel ? (ElsaPoint){22, 191} : (ElsaPoint){18, 192};
    ElsaPoint p = aim == ElsaAimLow ? low : side;
    return (ElsaPoint){(mirrored ? 96 - p.x : p.x - 96) / 208, (104 - p.y) / 208};
}

static inline ElsaAim elsaAimFor(ElsaPose pose) {
    return pose.row == ElsaReachRow ? ElsaAimHigh : pose.row == ElsaExtraRow + 5 ? ElsaAimLow : ElsaAimSide;
}

static inline void elsaReach(ElsaChase *c, ElsaPoint p, ElsaBounds area, double h,
                             intptr_t count, bool realOnly, double now, bool down, bool reduced) {
    bool ready = elsaNearTap(c, p);
    double room = elsaSpan(h, count) - 0.13 * h;
    bool mirror = ready ? c->tap.mirrored : (p.x - area.left >= room &&
                  (area.right - p.x < room || c->position.x < p.x));
    intptr_t actor = mirror ? count - 1 : 0;
    ElsaAim aim = ready ? c->tap.aim :
        p.y > area.top - h * .84 ? ElsaAimHigh :
        p.y < area.bottom + h * .93 ? ElsaAimLow :
        c->placed && p.y > c->position.y + h * .28 ? ElsaAimHigh :
        c->placed && p.y < c->position.y - h * .28 ? ElsaAimLow : ElsaAimSide;
    ElsaPoint pad = elsaContact(!realOnly && actor == 0, mirror, aim);
    ElsaPoint target = {p.x - elsaActorX(0, h, actor, count) - pad.x * h, p.y - pad.y * h};
    double travel = ready && c->tap.frame > 0 ? 0.035 : 0.092;
    c->tap = (ElsaTap){p, c->placed ? c->position : target, target, now,
                        down ? now + (reduced ? 0 : travel) : INFINITY, INFINITY,
                        actor, 0, true, mirror, false, aim};
    c->velocity = (ElsaPoint){0, 0};
    c->placed = c->checked = true;
}

static inline void elsaRelease(ElsaChase *c, double now) {
    if (c->tap.active && isfinite(c->tap.hit) && !isfinite(c->tap.release))
        c->tap.release = fmax(now, c->tap.hit + 0.115);
}

static inline bool elsaTouchStep(ElsaChase *c, ElsaPoint pointer, double now, double h, bool reduced) {
    ElsaTap *t = &c->tap;
    if (!t->active) return false;
    double age = now - t->start, pressed = now - t->hit, away = now - t->release;
    bool hovering = !isfinite(t->hit);
    if ((!elsaNearTap(c, pointer) && !isfinite(t->release)) || (hovering && age > 2.4) ||
        away >= (reduced ? 0 : 0.22)) {
        t->active = false;
        return false;
    }
    double duration = hovering ? 0.16 : t->hit - t->start;
    double progress = reduced ? 1 : elsaEase(age / duration);
    double retreat = hovering ? 1 : elsaEase(away / 0.22);
    double side = t->mirrored ? -1 : 1;
    double rise = t->aim == ElsaAimHigh ? -.14 : t->aim == ElsaAimLow ? .075 : -.015;
    ElsaPoint target = {t->contact.x + side * h * 0.085 * retreat, t->contact.y + h * rise * retreat};
    c->position.x = t->from.x + (target.x - t->from.x) * progress;
    c->position.y = t->from.y + (target.y - t->from.y) * progress;
    if (!reduced && away >= 0)
        c->position.y += h * 0.045 * sin(3.141592653589793 * fmin(1, away / 0.11));
    double anticipation = hovering ? progress * (1 - elsaEase((age - 2.12) / .26)) : 0;
    if (hovering) t->frame = anticipation < 0.6 ? 0 : 1;
    else if (away >= 0) t->frame = away < 0.075 ? 2 : away < 0.155 ? 1 : 0;
    else if (pressed >= 0) t->frame = 3;
    else t->frame = duration < 0.05 || progress > 0.58 ? 2 : progress > 0.13 ? 1 : 0;
    if (t->aim != ElsaAimHigh) {
        if (hovering) t->frame = (intptr_t)round(4 * anticipation);
        else if (away >= 0) t->frame = (intptr_t)round(7 * (1 - retreat));
        else if (pressed >= 0) t->frame = 7;
        else t->frame = (intptr_t)round(7 - (duration < .05 ? 3 : 7) * (1 - progress));
    }
    t->impact = !reduced && pressed >= 0 && pressed < 0.095;
    c->chasing = progress < 1 || (pressed >= 0 && pressed < 0.15) || away >= 0 || (hovering && age > 2.1);
    c->gait = elsaCell(0, 0);
    if (hovering && elsaDistance(c->position, target, h, h) > 0.6)
        c->gait = elsaCell(target.x < c->position.x ? 2 : 1, (intptr_t)(age * 22) % 8);
    c->previous = pointer;
    c->stillFor = 0.2;
    return true;
}

static inline ElsaPose elsaActorPose(const ElsaChase *c, ElsaRoutine r, bool pixel, double now,
                                     ElsaPoint delta, intptr_t index, bool reduced) {
    if (!c->tap.active) return elsaPose(r, pixel, now, delta, c->gait, index > 0, reduced);
    if (c->gait.row) return c->gait;
    if (index != c->tap.actor) return elsaLook(delta);
    ElsaPose p = c->tap.aim == ElsaAimHigh ? elsaCell(ElsaReachRow, c->tap.frame) :
        elsaExtra((c->tap.aim == ElsaAimSide ? 32 : 40) + (int)c->tap.frame);
    p.mirrored = c->tap.mirrored;
    if (c->tap.impact) {
        p.accent = ElsaAccentTap;
        p.phase = (now - c->tap.hit) / .095;
    }
    return p;
}

static inline void elsaFollow(ElsaChase *c, ElsaPoint pointer, ElsaBounds screen, double height,
                              intptr_t count, double dt, bool reduced) {
    const double half = elsaSpan(height, count) / 2;
    const double rx = half + height * 0.45, ry = height * 0.98;
    // Leave headroom above the cats for a jump and a heart.
    ElsaBounds bounds = {screen.left + half + 3, screen.bottom + height / 2 + 3,
                         screen.right - half - 3, screen.top - height * 0.98 - 3};
    ElsaPoint current = c->position;
    if (!c->placed) {
        current.x = pointer.x + rx * 0.87;
        current.y = pointer.y - ry * 0.5;
    }
    double d = elsaDistance(current, pointer, rx, ry);
    bool same = c->previous.x == pointer.x && c->previous.y == pointer.y;
    c->stillFor = same ? c->stillFor + dt : 0;
    if (!same) c->checked = false;
    c->previous = pointer;
    // Let the pointer cross Elsa on direction changes instead of pushing her ahead.
    if (c->placed && ((d < 1 && c->stillFor < 0.12) || (!c->chasing && d >= 0.82 && d <= 1.35))) {
        c->chasing = false;
        c->velocity = (ElsaPoint){0, 0};
        c->gait = elsaCell(0, 0);
        return;
    }
    ElsaPoint target = {pointer.x + (current.x - pointer.x) / fmax(0.01, d),
                        pointer.y + (current.y - pointer.y) / fmax(0.01, d)};
    target = elsaClamp(target, bounds);
    if (elsaDistance(target, pointer, rx, ry) < 0.9) {
        // Near an edge, choose the closest free spot outside the cursor's hit area.
        ElsaPoint spots[] = {{pointer.x + rx, pointer.y}, {pointer.x - rx, pointer.y},
                             {pointer.x, pointer.y - ry}, {pointer.x, pointer.y + ry}};
        double best = INFINITY;
        for (int i = 0; i < 4; i++) {
            ElsaPoint p = elsaClamp(spots[i], bounds);
            double cost = elsaDistance(p, current, 1, 1);
            if (cost < best && elsaDistance(p, pointer, rx, ry) >= 0.9) {
                target = p;
                best = cost;
            }
        }
    }
    elsaMove(c, target, height, dt, reduced);
    c->position = elsaClamp(c->position, bounds);
}

#include "Effects.h"
