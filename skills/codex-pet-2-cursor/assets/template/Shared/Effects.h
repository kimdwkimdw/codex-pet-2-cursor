#pragma once

// Shape coordinates use one sprite height, relative to the moving body center.
enum { ElsaInkLimit = 32 };
typedef enum __attribute__((enum_extensibility(closed))) {
    ElsaShapeDisk, ElsaShapeStroke, ElsaShapeVoice, ElsaShapeHeart
} ElsaShape;
typedef struct {
    ElsaShape shape;
    unsigned color;
    double x, y, u, v, size;
} ElsaMark;

static inline ElsaMark elsaDot(double x, double y, double r, unsigned color) {
    return (ElsaMark){ElsaShapeDisk, color, x, y, 0, 0, r};
}
static inline ElsaMark elsaLine(double x, double y, double u, double v, double width, unsigned color) {
    return (ElsaMark){ElsaShapeStroke, color, x, y, u, v, width};
}

static inline int elsaEffects(ElsaPose p, bool pixel, ElsaPoint cursor, ElsaMark *out) {
    const double tau = 6.283185307179586, t = p.phase;
    const unsigned cream = 0xfff4ce, peach = 0xff829b, violet = 0x7962d5;
    int n = 0;
    switch (p.accent) {
    case ElsaAccentNone: break;
    case ElsaAccentTap: {
        ElsaPoint pad = elsaContact(pixel, p.mirrored, elsaAimFor(p));
        for (int i = -1; i <= 1; i++) {
            double a = i * .74, dx = cos(a) * (p.mirrored ? 1 : -1), dy = sin(a);
            double inside = .088 + t * .10, outside = .186 + t * .048;
            out[n++] = elsaLine(pad.x + dx*inside, pad.y + dy*inside, pad.x + dx*outside,
                                pad.y + dy*outside, .035 - .015*t, 0xffdb92);
        }
        break;
    }
    case ElsaAccentHeart:
        out[n++] = (ElsaMark){ElsaShapeHeart, 0xff5986, .32, .43 + .20*t, 0, 0, .095 + .05*sin(t*tau*.5)};
        break;
    case ElsaAccentSleep:
        for (int i = 0; i < 2; i++) {
            double x = .16 + i*.13, y = .19 + i*.12 + .032*sin(t*2.7 + i);
            double w = i ? .074 : .10;
            out[n++] = elsaLine(x, y, x+w, y, .027, 0xcddaff);
            out[n++] = elsaLine(x, y, x+w, y+w, .027, 0xcddaff);
            out[n++] = elsaLine(x, y+w, x+w, y+w, .027, 0xcddaff);
        }
        break;
    case ElsaAccentLoad:
        for (int i = 0; i < 8; ++i) {
            double a = tau * (i/8.0 - t*1.12);
            out[n++] = elsaDot(.33 + .128*cos(a), .46 + .128*sin(a), .017 + .004*i,
                               i > 5 ? cream : i > 2 ? 0xc5c2ff : violet);
        }
        break;
    case ElsaAccentVoice: {
        double y = .63 + .036 * sin(t*tau*.5);
        out[n++] = (ElsaMark){ElsaShapeVoice, 0xffffff, 0, y, 0, 0, p.level};
        for (int i = 0; i < 7; i++) {
            double x = (i - 3) * .069;
            out[n++] = elsaLine(x-.014, y-.062, x+.014, y-.062, .029, p.level * 7 > i ? violet : 0xd7d4e9);
        }
        break;
    }
    case ElsaAccentStars:
        for (int i = 0; i < 3; i++) {
            double a = t * 6.8 + tau*i/3;
            double x = .32*cos(a), y = .41 + .097*sin(a), s = .069 + .018*sin(a);
            for (int j = 0; j < 3; ++j) {
                double dx = s*cos(a+j*tau/6), dy = s*sin(a+j*tau/6);
                out[n++] = elsaLine(x-dx, y-dy, x+dx, y+dy, .032, j ? 0xffce60 : cream);
            }
        }
        break;
    case ElsaAccentYarn: {
        double side = p.mirrored ? -1 : 1, x = side*(p.column < 6 ? .232 : .37), y = -.409;
        double dx = cursor.x - x, dy = cursor.y - y, length = fmax(.001, hypot(dx, dy));
        // Leave the exact pointer hotspot clear. Bound the rope when the pointer jumps displays.
        double lengthToBall = fmin(1.64, fmax(.16, length - .195));
        double bx = x + dx*lengthToBall/length, by = y + dy*lengthToBall/length;
        double px = x, py = y;
        for (int i = 1; i <= 12; ++i) {
            double f = i / 12.0, bend = f*(1-f)*(.73 + .13*cos(t*7));
            double qx = x + f*(bx-x) + .20*bend*sin(f*tau - t*9);
            double qy = y + f*(by-y) - bend;
            out[n++] = elsaLine(px, py, qx, qy, .027, peach);
            px = qx; py = qy;
        }
        out[n++] = elsaDot(bx, by, .145, 0x9e3a65);
        out[n++] = elsaDot(bx, by+.006, .132, peach);
        double a = t*4*side, ax = cos(a), ay = sin(a);
        for (int i = -1; i <= 1; ++i) {
            double w = i ? .092 : .114, cx = bx + ay*i*.064, cy = by - ax*i*.064;
            out[n++] = elsaLine(cx-w*ax, cy-w*ay, cx+w*ax, cy+w*ay, .022, 0xffcfba);
        }
        out[n++] = elsaLine(bx + .117*ay, by - .117*ax, bx - .117*ay, by + .117*ax, .028, 0xcf4770);
        break;
    }
    }
    return n;
}
