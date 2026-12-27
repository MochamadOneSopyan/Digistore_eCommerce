// Renderer sprite 3D (SDF ray marching) untuk mini-game DigiStore.
// Dipanggil oleh build_assets.py; menulis RGBA mentah ke file keluaran.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <atomic>
#include <vector>
using std::max; using std::min;
const float PI = 3.14159265f;

struct V { float x, y, z; };
static inline V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V operator*(V a, float s) { return {a.x * s, a.y * s, a.z * s}; }
static inline V operator*(V a, V b) { return {a.x * b.x, a.y * b.y, a.z * b.z}; }
static inline float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline float len(V a) { return sqrtf(dot(a, a)); }
static inline V norm(V a) { return a * (1.f / max(1e-6f, len(a))); }
static inline V mix(V a, V b, float t) { return a * (1 - t) + b * t; }
static inline V cross(V a, V b) { return {a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x}; }
static inline float cl(float x, float a = 0, float b = 1) { return x < a ? a : (x > b ? b : x); }
static inline float ss(float a, float b, float x) { x = cl((x - a) / (b - a)); return x * x * (3 - 2 * x); }
static inline V rx(V p, float a) { float c = cosf(a), s = sinf(a); return {p.x, c*p.y - s*p.z, s*p.y + c*p.z}; }
static inline V ry(V p, float a) { float c = cosf(a), s = sinf(a); return {c*p.x + s*p.z, p.y, -s*p.x + c*p.z}; }
static inline V rz(V p, float a) { float c = cosf(a), s = sinf(a); return {c*p.x - s*p.y, s*p.x + c*p.y, p.z}; }

static float hash(int x, int y, int z) {
  unsigned h = x * 374761393u + y * 668265263u + z * 2147483647u;
  h = (h ^ (h >> 13)) * 1274126177u; return ((h ^ (h >> 16)) & 0xffff) / 65535.f;
}
static float noise(V p) {
  int X = (int)floorf(p.x), Y = (int)floorf(p.y), Z = (int)floorf(p.z);
  float f = p.x - X, g = p.y - Y, h = p.z - Z;
  f = f*f*(3-2*f); g = g*g*(3-2*g); h = h*h*(3-2*h);
  auto L = [](float a, float b, float t) { return a + (b - a) * t; };
  return L(L(L(hash(X,Y,Z),hash(X+1,Y,Z),f), L(hash(X,Y+1,Z),hash(X+1,Y+1,Z),f), g),
           L(L(hash(X,Y,Z+1),hash(X+1,Y,Z+1),f), L(hash(X,Y+1,Z+1),hash(X+1,Y+1,Z+1),f), g), h);
}
static float fbm(V p) { return noise(p)*.5f + noise(p*2.1f)*.27f + noise(p*4.3f)*.15f + noise(p*8.7f)*.08f; }

// ---------- primitif ----------
static inline float box(V p, V b, float r) {
  V q = {fabsf(p.x)-b.x+r, fabsf(p.y)-b.y+r, fabsf(p.z)-b.z+r};
  V m = {max(q.x,0.f), max(q.y,0.f), max(q.z,0.f)};
  return len(m) + min(max(q.x, max(q.y, q.z)), 0.f) - r;
}
static inline float cap(V p, V a, V b, float r1, float r2) {
  V pa = p - a, ba = b - a; float h = cl(dot(pa, ba) / max(1e-6f, dot(ba, ba)));
  return len(pa - ba * h) - (r1 + (r2 - r1) * h);
}
static inline float ell(V p, V r) {
  V a = {p.x/r.x, p.y/r.y, p.z/r.z}, b = {a.x/r.x, a.y/r.y, a.z/r.z};
  float k0 = len(a), k1 = len(b); return k1 < 1e-5f ? -min(r.x, min(r.y, r.z)) : k0 * (k0 - 1) / k1;
}
static inline float cylZ(V p, float r, float h, float e = .008f) {
  float dx = sqrtf(p.x*p.x + p.y*p.y) - r + e, dy = fabsf(p.z) - h + e;
  float mx = max(dx,0.f), my = max(dy,0.f); return min(max(dx,dy),0.f) + sqrtf(mx*mx+my*my) - e;
}
static inline float cylY(V p, float r, float h, float e = .008f) { return cylZ({p.x, p.z, p.y}, r, h, e); }
static inline float cylX(V p, float r, float h, float e = .008f) { return cylZ({p.z, p.y, p.x}, r, h, e); }
static inline float smin(float a, float b, float k) { float h = max(k - fabsf(a-b), 0.f) / k; return min(a,b) - h*h*k*.25f; }

enum M { SKIN, CLOTH, PANTS, VEST, PACK, HELM, BOOT, GLOVE, GUN, STEEL, ACC, GLOW, BRASS, HAIR, EYE, BONE,
         ARMOR, CLAW, WOOD, PAINT, GLASS, RUBBER, CONC, BAND, DARK };
struct H { float d; int m; };
static inline void add(H& h, float d, int m) { if (d < h.d) h = {d, m}; }

// ---------- adegan ----------
struct Cfg {
  std::string kind; int type = 0, weapon = 1; float phase = 0; bool leader = false;
} C;
struct Leg { V hip, knee, ankle, toe; };
struct Arm { V sh, el, ha; };
static Leg legs[2]; static Arm arms[2]; static V gunPos; static float bob, sway;

static V elbow(V s, V h, float l1, float l2, V pole) {
  V d = h - s; float D = min(len(d), (l1 + l2) * .999f); V u = norm(d);
  float a = (l1*l1 - l2*l2 + D*D) / (2*D), r = sqrtf(max(0.f, l1*l1 - a*a));
  V w = norm(pole - u * dot(pole, u)); return s + u * a + w * r;
}
static Leg mkLeg(float x, float hipY, float ph, float amp, float l1, float l2, float base, float lift) {
  float a = amp * sinf(ph) + .1f, b = base + lift * max(0.f, cosf(ph));
  Leg g; g.hip = {x, hipY, 0};
  g.knee = g.hip + V{0, -l1*cosf(a), l1*sinf(a)};
  float c = a - b; g.ankle = g.knee + V{0, -l2*cosf(c), l2*sinf(c)};
  float t = c * .55f; g.toe = g.ankle + V{0, sinf(t)*.17f - .02f, cosf(t)*.17f};
  return g;
}

// Senjata: laras ke arah +z, titik asal di gagang.
static H weapon(V p, int w) {
  H h{1e9f, GUN};
  if (w == 1) {                                                   // Senapan serbu
    add(h, box(p-V{0,.02f,.10f}, {.036f,.058f,.19f}, .014f), GUN);
    add(h, box(p-V{0,.03f,.40f}, {.040f,.045f,.14f}, .016f), ACC);
    add(h, cylZ(p-V{0,.03f,.64f}, .017f, .13f), STEEL);
    add(h, cylZ(p-V{0,.03f,.76f}, .028f, .04f), GUN);
    add(h, box(rx(p-V{0,-.12f,.20f}, .28f), {.024f,.105f,.045f}, .012f), STEEL);
    add(h, box(rx(p-V{0,-.09f,-.03f}, -.35f), {.022f,.07f,.03f}, .012f), GUN);
    add(h, box(p-V{0,.015f,-.17f}, {.022f,.025f,.10f}, .01f), STEEL);
    add(h, box(p-V{0,-.01f,-.28f}, {.030f,.070f,.045f}, .014f), ACC);
    add(h, cylZ(p-V{0,.122f,.12f}, .034f, .085f), GUN);
    add(h, cylZ(p-V{0,.122f,.037f}, .026f, .006f, .002f), GLOW);
    add(h, box(p-V{0,.085f,.12f}, {.015f,.02f,.04f}, .004f), STEEL);
  } else if (w == 2) {                                            // Senapan mesin
    add(h, box(p-V{0,.02f,.10f}, {.050f,.070f,.22f}, .016f), GUN);
    add(h, box(p-V{0,.095f,.14f}, {.042f,.018f,.15f}, .01f), ACC);
    float jac = cylZ(p-V{0,.03f,.50f}, .052f, .19f);
    float slots = max(fabsf(fmodf(p.z + 10, .075f) - .0375f) - .018f, -(sqrtf(p.x*p.x+(p.y-.03f)*(p.y-.03f)) - .044f));
    add(h, jac, slots < 0 && jac < .02f ? DARK : STEEL);
    add(h, cylZ(p-V{0,.03f,.78f}, .022f, .13f), GUN);
    add(h, cylZ(p-V{0,.03f,.90f}, .038f, .035f), ACC);
    add(h, cylX(p-V{0,-.12f,.16f}, .125f, .062f, .016f), GUN);
    add(h, cylX(p-V{0,-.12f,.16f}, .075f, .070f, .01f), ACC);
    add(h, box(rx(p-V{0,-.10f,-.06f}, -.35f), {.024f,.07f,.03f}, .012f), GUN);
    add(h, box(p-V{0,0,-.24f}, {.034f,.065f,.12f}, .018f), ACC);
    for (int s = -1; s <= 1; s += 2) add(h, cap(p, {.03f*s,-.01f,.66f}, {.10f*s,-.17f,.72f}, .011f, .011f), STEEL);
  } else if (w == 3) {                                            // Minigun
    add(h, cylZ(p-V{0,0,.04f}, .115f, .15f, .03f), ACC);
    add(h, cylZ(p-V{0,0,-.13f}, .085f, .05f, .02f), GUN);
    add(h, cylZ(p-V{0,0,.21f}, .098f, .035f), GUN);
    float a = atan2f(p.y, p.x) + C.phase * 1.7f, k = PI / 3; a = a - k * roundf(a / k);
    float r = sqrtf(p.x*p.x + p.y*p.y); V q{r*cosf(a) - .066f, r*sinf(a), p.z};
    add(h, cylZ(q-V{0,0,.56f}, .0235f, .34f), STEEL);
    add(h, cylZ(p-V{0,0,.50f}, .096f, .022f), GUN);
    add(h, cylZ(p-V{0,0,.84f}, .098f, .030f), GUN);
    add(h, box(p-V{0,.15f,.03f}, {.02f,.02f,.11f}, .01f), GUN);
    add(h, box(p-V{0,.115f,-.06f}, {.018f,.05f,.018f}, .008f), GUN);
    add(h, box(p-V{0,.115f,.12f}, {.018f,.05f,.018f}, .008f), GUN);
    add(h, box(p-V{-.155f,-.09f,-.02f}, {.055f,.10f,.10f}, .016f), GUN);
    for (int i = 0; i < 6; i++) { float t = i / 5.f;
      add(h, cylX(p-V{-.14f+.06f*t, .02f+.05f*sinf(t*PI), .05f+.018f*(i%2)}, .017f, .035f), BRASS); }
  } else {                                                        // Meriam plasma
    add(h, box(p-V{0,.02f,.02f}, {.085f,.095f,.24f}, .035f), ACC);
    add(h, box(p-V{0,.025f,.0f}, {.092f,.030f,.17f}, .01f), GUN);
    add(h, cylZ(p-V{0,.02f,-.27f}, .080f, .07f, .025f), GUN);
    add(h, cylZ(p-V{0,.02f,-.335f}, .050f, .012f, .004f), GLOW);
    add(h, cylZ(p-V{0,.02f,.46f}, .048f, .22f), GLOW);
    for (int i = 0; i < 4; i++) add(h, cylZ(p-V{0,.02f,.31f+.105f*i}, .088f, .024f, .01f), i%2 ? ACC : GUN);
    for (int s = -1; s <= 1; s += 2) add(h, box(p-V{.078f*s,.02f,.60f}, {.020f,.034f,.19f}, .012f), GUN);
    add(h, box(p-V{0,.10f,.60f}, {.034f,.018f,.17f}, .01f), GUN);
    add(h, ell(p-V{0,.02f,.74f}, {.052f,.052f,.052f}), GLOW);
    add(h, box(rx(p-V{0,-.12f,-.02f}, -.3f), {.026f,.075f,.034f}, .012f), GUN);
    add(h, box(p-V{0,.145f,-.02f}, {.026f,.034f,.09f}, .012f), GUN);
    add(h, box(p-V{0,.15f,-.112f}, {.018f,.02f,.006f}, .003f), GLOW);
  }
  return h;
}
static const float GS = 1.38f;  // senjata diperbesar supaya terbaca di layar kecil
static float gunPitch = .06f;

static void poseSoldier() {
  float f = C.phase; bob = .045f * fabsf(sinf(f)); sway = .03f * sinf(f);
  legs[0] = mkLeg(-.115f, .80f + bob, f, .85f, .36f, .36f, .22f, 1.0f);
  legs[1] = mkLeg(.115f, .80f + bob, f + PI, .85f, .36f, .36f, .22f, 1.0f);
  int w = C.weapon;
  gunPos = w == 3 ? V{.38f, 1.00f, .14f} : (w == 4 ? V{.32f, 1.36f, .10f} : V{.33f, 1.20f, .22f});
  gunPos = gunPos + V{sway * .4f, bob * .8f, 0};
  V r = gunPos + V{0, w == 3 ? .20f : -.10f, w == 3 ? .0f : -.02f};
  V l = gunPos + V{-.03f, w == 3 ? .02f : -.05f, w == 1 ? .50f : (w == 4 ? .30f : .36f)};
  if (w == 3) { r = gunPos + V{.0f, .02f, -.2f}; l = gunPos + V{-.02f, .20f, .06f}; }
  V sR{.27f, 1.26f + bob, .05f}, sL{-.27f, 1.26f + bob, .05f};
  arms[1] = {sR, elbow(sR, r, .27f, .27f, {.8f, -.6f, -.5f}), r};
  arms[0] = {sL, elbow(sL, l, .32f, .34f, {-.8f, -.7f, .0f}), l};
}

static H soldier(V p) {
  H h{1e9f, CLOTH};
  for (auto& g : legs) {
    float d = smin(cap(p, g.hip, g.knee, .125f, .100f), cap(p, g.knee, g.ankle, .100f, .080f), .05f);
    add(h, d, PANTS);
    add(h, box(p - g.knee - V{0, 0, .055f}, {.075f,.085f,.055f}, .035f), VEST);
    add(h, smin(cap(p, g.ankle + V{0,.07f,0}, g.ankle, .098f, .095f), cap(p, g.ankle + V{0,-.02f,-.01f}, g.toe, .088f, .080f), .04f), BOOT);
  }
  V t = rx(p - V{0, .86f + bob, 0}, .14f); t = ry(t, sway * 1.2f);
  add(h, ell(t - V{0,-.02f,0}, {.20f,.13f,.155f}), PANTS);
  add(h, box(t - V{0,.05f,0}, {.205f,.035f,.155f}, .03f), BOOT);
  float body = smin(ell(t - V{0,.34f,0}, {.245f,.24f,.17f}), box(t - V{0,.15f,0}, {.18f,.15f,.13f}, .08f), .08f);
  add(h, body, CLOTH);
  add(h, box(t - V{0,.27f,.02f}, {.225f,.205f,.175f}, .07f), VEST);
  for (int i = -1; i <= 1; i++) add(h, box(t - V{.135f*i,.15f,.19f}, {.055f,.07f,.035f}, .018f), PACK);
  for (int s = -1; s <= 1; s += 2) add(h, box(t - V{.135f*s,.47f,.0f}, {.042f,.03f,.17f}, .02f), PACK);
  // ransel + gulungan matras
  add(h, box(t - V{0,.29f,-.235f}, {.175f,.185f,.095f}, .05f), PACK);
  add(h, box(t - V{0,.21f,-.335f}, {.115f,.085f,.035f}, .025f), PACK);
  add(h, box(t - V{0,.235f,-.373f}, {.03f,.018f,.008f}, .004f), BRASS);
  add(h, cylX(t - V{0,.515f,-.235f}, .070f, .20f, .03f), ACC);
  for (int s = -1; s <= 1; s += 2) add(h, cylX(t - V{.115f*s,.515f,-.235f}, .076f, .016f), BOOT);
  if (C.leader) {
    add(h, cap(t, {-.15f,.45f,-.27f}, {-.17f,1.02f,-.30f}, .012f, .007f), GUN);
    add(h, ell(t - V{-.17f,1.03f,-.30f}, {.022f,.022f,.022f}), GLOW);
  }
  // lengan
  for (auto& a : arms) {
    add(h, ell(p - a.sh, {.115f,.11f,.115f}), CLOTH);
    add(h, smin(cap(p, a.sh, a.el, .092f, .078f), cap(p, a.el, a.ha, .078f, .060f), .04f), CLOTH);
    V fd = norm(a.ha - a.el);
    add(h, cap(p, a.ha - fd * .05f, a.ha + fd * .03f, .068f, .064f), GLOVE);
    V od = norm(a.sh * V{1,0,0});
    add(h, ell(p - a.sh - od * .035f - V{0,.035f,0}, {.10f,.085f,.115f}), HELM);
  }
  // kepala + helm
  V q = p - V{sway * .3f, 1.60f + bob, .07f};
  add(h, cap(q, {0,-.22f,-.02f}, {0,-.06f,0}, .085f, .09f), SKIN);
  add(h, ell(q, {.165f,.185f,.175f}), SKIN);
  add(h, box(q - V{0,.0f,.145f}, {.115f,.042f,.045f}, .03f), GLASS);
  V e = q - V{0,.055f,-.01f};
  float hel = max(ell(e, {.222f,.215f,.240f}), -(e.y + .045f + .25f * max(0.f, -e.z)));
  add(h, hel, HELM);
  add(h, max(fabsf(ell(e, {.228f,.221f,.246f})) - .010f, fabsf(e.y + .018f) - .022f), BOOT);
  add(h, box(e - V{0,.0f,.235f}, {.15f,.014f,.055f}, .012f), HELM);
  for (int s = -1; s <= 1; s += 2) add(h, cylX(q - V{.195f*s,-.02f,0}, .066f, .035f, .015f), GUN);
  add(h, max(fabsf(ell(e, {.230f,.224f,.249f})) - .008f, fabsf(e.x) - .028f), max(0.f, e.y) > 0.02f ? (C.leader ? BRASS : ACC) : HELM);
  // senjata
  V g = rx(p - gunPos, gunPitch) * (1 / GS); H w = weapon(g, C.weapon); add(h, w.d * GS, w.m);
  return h;
}

// ---------- zombie ----------
struct ZP { float hipY, sw, chX, chY, chZ, armR, foreR, legR, headR, l1, l2, a1, a2, lean; } Z;
static void poseZombie() {
  int t = C.type; float f = C.phase;
  Z = t == 4 ? ZP{.98f,.50f,.46f,.40f,.33f,.165f,.20f,.185f,.205f,.45f,.45f,.44f,.46f,.42f}
    : t == 3 ? ZP{.86f,.38f,.35f,.33f,.26f,.130f,.135f,.150f,.200f,.40f,.40f,.34f,.34f,.30f}
             : ZP{.80f,.245f,.215f,.24f,.155f,.075f,.066f,.100f,.200f,.37f,.37f,.30f,.30f,.30f};
  bob = .035f * fabsf(cosf(f)); sway = .07f * sinf(f);
  float x = t >= 3 ? .20f : .115f;
  legs[0] = mkLeg(-x, Z.hipY + bob, f, .52f, Z.l1, Z.l2, .28f, .55f);
  legs[1] = mkLeg(x, Z.hipY + bob, f + PI, .52f, Z.l1, Z.l2, .28f, .55f);
  float sy = Z.hipY + Z.chY * 1.62f + bob, sz = .10f + Z.lean * .35f;
  for (int i = 0; i < 2; i++) {
    float s = i ? 1.f : -1.f, k = sinf(f + (i ? 1.2f : 0));
    V S{s * Z.sw + sway, sy, sz}; V Ha;
    if (t == 4) Ha = S + V{s * .20f, -.42f + .14f * k, .46f + .12f * k};
    else if (t == 3) Ha = S + V{s * .12f, -.22f + .10f * k, .46f + .06f * k};
    else Ha = S + V{s * (.02f + .05f * k), -.04f + .13f * k - (i ? .10f : 0), .52f - .05f * fabsf(k)};
    arms[i] = {S, elbow(S, Ha, Z.a1, Z.a2, {s * .7f, t == 4 ? .3f : -.7f, -.1f}), Ha};
  }
}
static H zombie(V p) {
  int t = C.type; H h{1e9f, SKIN}; bool big = t >= 3;
  for (auto& g : legs) {
    float d = smin(cap(p, g.hip, g.knee, Z.legR * 1.15f, Z.legR * .85f), cap(p, g.knee, g.ankle, Z.legR * .85f, Z.legR * .62f), .05f);
    add(h, d, PANTS);
    add(h, smin(cap(p, g.ankle, g.toe, Z.legR * .74f, Z.legR * .66f), cap(p, g.ankle, g.ankle + V{0,.08f,0}, Z.legR*.7f, Z.legR*.7f), .03f), t == 4 ? SKIN : BOOT);
  }
  V c = p - V{sway * .6f, Z.hipY + bob, 0}; V q = rx(c, Z.lean);
  add(h, ell(q, {Z.chX * (big ? .70f : .85f), .15f * (big ? 1.2f : 1), Z.chZ * .85f}), PANTS);
  float chest = smin(ell(q - V{0, Z.chY * 1.25f, 0}, {Z.chX, Z.chY * .85f, Z.chZ}),
                     ell(q - V{0, Z.chY * .50f, 0}, {Z.chX * .78f, Z.chY * .72f, Z.chZ * .86f}), .10f);
  if (t == 4) {
    chest = smin(chest, ell(q - V{0, Z.chY * 1.75f, -.10f}, {.40f,.22f,.27f}), .12f);
    for (int s = -1; s <= 1; s += 2) chest = smin(chest, ell(q - V{.17f*s, Z.chY * 1.35f, .22f}, {.17f,.14f,.12f}), .05f);
  }
  add(h, chest, CLOTH);
  for (int i = 0; i < 2; i++) {
    Arm& a = arms[i]; float s = i ? 1.f : -1.f;
    float d = smin(cap(p, a.sh, a.el, Z.armR * 1.1f, Z.armR * .9f), cap(p, a.el, a.ha, Z.foreR, Z.foreR * (t == 4 ? 1.05f : .72f)), .05f);
    d = smin(d, ell(p - a.sh, V{1,1,1} * (Z.armR * (big ? 1.5f : 1.35f))), .06f);
    if (t == 4) h.d = smin(h.d, d, .06f) < h.d && h.m == CLOTH ? smin(h.d, d, .06f) : h.d;
    add(h, d, HAIR + 100);                      // lengan: kulit/lengan baju ditentukan saat mewarnai
    V fd = norm(a.ha - a.el), side = norm(cross(fd, {0,1,0}));
    float hr = Z.foreR * (t == 4 ? 1.0f : .95f);
    add(h, ell(p - a.ha - fd * hr * .5f, V{1,1,1} * (hr * 1.08f)), SKIN);
    for (int k = -1; k <= 2; k++) {
      V b = a.ha + fd * (hr * 1.1f) + side * (k * hr * .52f - hr * .25f);
      V e = b + fd * (hr * 1.0f) + V{0, -hr * .55f, 0};
      add(h, cap(p, b, e, hr * .27f, hr * .20f), SKIN);
      add(h, cap(p, e, e + fd * (hr * .45f) + V{0, -hr * .35f, 0}, hr * .17f, .004f), CLAW);
    }
    if (t == 3) {
      add(h, max(fabsf(ell(p - a.sh - V{.05f*s,.05f,0}, {.23f,.20f,.23f})) - .02f, -(p.y - a.sh.y + .02f)), ARMOR);
      add(h, cap(p, a.sh + V{.10f*s,.20f,0}, a.sh + V{.17f*s,.36f,0}, .045f, .004f), STEEL);
      V m = a.el + (a.ha - a.el) * .5f; add(h, cap(p, m - fd * .09f, m + fd * .09f, .165f, .155f), ARMOR);
    }
    if (t == 4) for (int k = 0; k < 3; k++) {
      V b = a.el + (a.ha - a.el) * (.1f + .3f * k); V o = norm(V{s * .8f, .75f, -.2f});
      add(h, cap(p, b + o * (Z.foreR * .8f), b + o * (Z.foreR + .20f - .03f * k), .055f, .004f), BONE);
    }
  }
  if (t == 3) {
    add(h, box(q - V{0,.42f,.22f}, {.27f,.24f,.07f}, .05f), ARMOR);
    add(h, box(q - V{0,.40f,.295f}, {.20f,.022f,.012f}, .006f), BAND);
    add(h, box(q - V{0,.50f,.295f}, {.20f,.022f,.012f}, .006f), BAND);
    add(h, cylZ(q - V{0,.02f,.26f}, .085f, .03f, .015f), BRASS);
  }
  if (t == 4) for (int k = 0; k < 4; k++)
    add(h, cap(q, {0, .35f + .16f*k, -.30f}, {0, .47f + .19f*k, -.56f + .04f*k}, .07f, .004f), BONE);
  // kepala
  float hy = Z.hipY + Z.chY * 2.18f + bob + (t == 4 ? -.02f : .10f), hz = .10f + Z.lean * (t == 4 ? 1.02f : .72f);
  V e = p - V{sway * 1.3f, hy, hz}; e = rz(e, .10f * sinf(C.phase) + (t < 3 ? .14f : 0)); e = rx(e, -.12f);
  float R = Z.headR;
  add(h, cap(p, {sway, hy - .22f, hz - .12f}, {sway * 1.2f, hy - .08f, hz - .03f}, R * .55f, R * .55f), SKIN);
  float sk = smin(ell(e - V{0,.03f,0}, {R*.96f,R*1.02f,R*1.02f}), ell(e - V{0,-R*.62f,R*.28f}, {R*.62f,R*.42f,R*.62f}), .06f);
  for (int s = -1; s <= 1; s += 2) sk = max(sk, -ell(e - V{R*.40f*s, R*.10f, R*1.0f}, {R*.27f,R*.22f,R*.22f}));
  sk = smin(sk, box(e - V{0,R*.38f,R*.80f}, {R*.62f,R*.10f,R*.16f}, R*.09f), .035f);
  sk = max(sk, -ell(e - V{0,-R*.62f,R*.92f}, {R*.42f,R*.26f,R*.36f}));
  if (t == 3) {
    float hel = max(ell(e - V{0,.03f,0}, {R*1.16f,R*1.2f,R*1.2f}), -(e.y - R*.28f));
    add(h, hel, ARMOR);
    add(h, max(fabsf(ell(e, {R*1.14f,R*1.25f,R*1.22f})) - .012f, max(fabsf(e.y + R*.75f) - R*.30f, -e.z)), ARMOR);
  }
  add(h, sk, SKIN);
  add(h, ell(e - V{0,-R*.62f,R*.62f}, {R*.40f,R*.25f,R*.2f}), DARK);
  for (int s = -1; s <= 1; s += 2) {
    add(h, ell(e - V{R*.40f*s, R*.10f, R*.80f}, V{1,1,1} * (R*.175f)), EYE);
    add(h, ell(e - V{R*.98f*s, 0, 0}, {R*.12f,R*.26f,R*.18f}), SKIN);
  }
  for (int k = -2; k <= 2; k++) {
    add(h, cap(e, {R*.15f*k, -R*.40f, R*.98f}, {R*.15f*k, -R*.56f, R*.99f}, R*.075f, R*.03f), BONE);
    add(h, cap(e, {R*.15f*k, -R*.88f, R*.86f}, {R*.15f*k, -R*.72f, R*.90f}, R*.07f, R*.03f), BONE);
  }
  if (t == 1) add(h, max(ell(e - V{0,.055f,-.02f}, {R*1.05f,R*1.08f,R*1.06f}), -(e.y - R*.35f - .05f*sinf(e.x*60) + .35f*min(0.f,e.z))), HAIR);
  if (t == 2) add(h, max(ell(e - V{0,.03f,-.03f}, {R*1.18f,R*1.2f,R*1.15f}), (e.z - R*.35f)), CLOTH);
  if (t == 4) for (int s = -1; s <= 1; s += 2) {
    V b{R*.62f*s, R*.75f, .02f}, m{R*1.5f*s, R*1.35f, .0f}, o{R*1.65f*s, R*2.3f, R*.5f};
    add(h, smin(cap(e, b, m, R*.33f, R*.22f), cap(e, m, o, R*.22f, .004f), .03f), BONE);
  }
  return h;
}

// ---------- properti ----------
static H prop(V p) {
  H h{1e9f, PAINT}; const std::string& k = C.kind;
  if (k == "barrel") {
    V q = p - V{0,.55f,0};
    float rib = .012f * ss(.5f, 1.f, cosf((q.y) * 17.f));
    add(h, cylY(q, .36f + rib, .52f, .035f), PAINT);
    add(h, cylY(q - V{0,.50f,0}, .375f, .03f, .015f), STEEL);
    add(h, cylY(q + V{0,.50f,0}, .375f, .03f, .015f), STEEL);
    add(h, max(cylY(q - V{0,.53f,0}, .33f, .03f), -(q.y - .505f)), PAINT);
    add(h, cylY(q - V{.15f,.53f,.1f}, .05f, .02f), STEEL);
    V b = ry(q, 0); if (b.z < 0) {                                // lambang petir menyala
      auto seg = [&](V a, V c, float r) { return cap({b.x, b.y, 0}, a, c, r, r * .5f); };
      float d = min(seg({.05f,.17f,0}, {-.06f,.0f,0}, .035f), min(seg({-.06f,.0f,0}, {.06f,.0f,0}, .026f), seg({.06f,.0f,0}, {-.05f,-.17f,0}, .035f)));
      add(h, max(d, fabsf(cylY(q, .385f, .5f)) - .012f), GLOW);
    }
  } else if (k == "car") {
    V q = p; q.x = fabsf(q.x);
    float bd = box(q - V{0,.42f,0}, {.62f,.20f,1.35f}, .12f);
    float dn = .05f * noise(p * 3.f);
    add(h, bd + dn, PAINT);
    float cab = box(rx(q - V{0,.80f,.12f}, 0), {.52f - .18f * cl(p.y - .62f), .26f, .68f - .45f * cl(p.y - .55f)}, .10f);
    add(h, cab + .01f, GLASS);
    add(h, box(q - V{0,1.03f,.12f}, {.46f,.035f,.44f}, .03f), PAINT);
    for (int s = -1; s <= 1; s += 2) {
      add(h, cap(q, {.52f,.62f,.12f+.66f*s}, {.44f,1.02f,.12f+.42f*s}, .035f, .035f), PAINT);
      if (!(s < 0 && p.x > 0)) add(h, cylX(q - V{.58f,.24f,.85f*s}, .25f, .10f, .05f), RUBBER);
      add(h, cylX(q - V{.66f,.24f,.85f*s}, .13f, .04f, .02f), STEEL);
    }
    add(h, box(q - V{0,.30f,-1.36f}, {.60f,.07f,.05f}, .03f), STEEL);
    add(h, box(q - V{.45f,.48f,-1.33f}, {.12f,.06f,.04f}, .02f), BAND);
  } else if (k == "lamp") {
    add(h, cylY(p - V{0,.10f,0}, .12f, .10f, .03f), CONC);
    add(h, cap(p, {0,.1f,0}, {0,2.9f,0}, .045f, .032f), GUN);
    add(h, cap(p, {0,2.88f,0}, {.62f,3.02f,0}, .032f, .026f), GUN);
    add(h, box(p - V{.70f,3.0f,0}, {.20f,.045f,.09f}, .03f), GUN);
    add(h, box(p - V{.70f,2.955f,0}, {.17f,.02f,.07f}, .01f), GLOW);
  } else if (k == "barrier") {
    float w = .30f - .18f * ss(.05f, .45f, p.y) - .03f * p.y;
    add(h, box(p - V{0,.42f,0}, {.95f, .42f, max(.09f, w)}, .03f) * .7f, CONC);
  } else if (k == "tree") {
    auto br = [&](V a, V b, float r1, float r2) { add(h, cap(p + V{.03f*sinf(p.y*7),0,.03f*cosf(p.y*6)}, a, b, r1, r2), WOOD); };
    br({0,0,0},{.05f,1.0f,0},.13f,.09f); br({.05f,1,0},{-.10f,1.9f,.05f},.09f,.05f); br({.05f,.95f,0},{.55f,1.6f,.1f},.06f,.03f);
    br({-.05f,1.4f,0},{-.6f,1.95f,-.1f},.05f,.02f); br({.4f,1.4f,.07f},{.45f,2.05f,0},.035f,.012f); br({-.1f,1.9f,.05f},{.2f,2.5f,0},.045f,.012f);
    br({-.1f,1.9f,.05f},{-.35f,2.45f,.1f},.04f,.012f); br({.5f,1.55f,.1f},{.9f,1.75f,0},.03f,.010f); br({0,.1f,0},{.25f,0,.1f},.08f,.03f); br({0,.1f,0},{-.2f,0,-.15f},.08f,.03f);
  } else if (k == "weapon") {
    return weapon(p, C.weapon);
  }
  return h;
}
static H map(V p) { return C.kind == "soldier" ? soldier(p) : (C.kind == "zombie" ? zombie(p) : prop(p)); }

// ---------- warna ----------
struct Mat { V c; float spec, gloss, metal; V em; };
static V rgb(int h) { auto f = [](int v) { return powf(v / 255.f, 2.2f); }; return {f((h>>16)&255), f((h>>8)&255), f(h&255)}; }
static Mat material(int m, V p) {
  Mat r{{.5f,.5f,.5f}, .15f, 12, 0, {0,0,0}}; const bool z = C.kind == "zombie"; const int t = C.type;
  bool arm = m >= 100; if (arm) m = SKIN;
  static const int acc[5] = {0, 0xC8A26A, 0xF97316, 0xFACC15, 0xE8EEF6};
  static const int glow[5] = {0, 0xFF4030, 0xFF7A1A, 0xFFC21A, 0x22E0FF};
  switch (m) {
    case SKIN:
      if (z) {
        V a = t == 4 ? rgb(0x8E3FC0) : t == 3 ? rgb(0x5B8F4A) : t == 2 ? rgb(0x8FAF6A) : rgb(0x86B84C);
        float n = fbm(p * 7.f); r.c = mix(a * .55f, a * 1.25f, ss(.3f, .7f, n)); r.spec = .35f; r.gloss = 24;
        if (n < .33f) r.c = mix(r.c, rgb(0x5A1E22), .55f);
        if (t == 4) { float v = fabsf(fbm(p * 3.2f + V{4,1,7}) - .5f); float g = 1 - ss(.0f, .035f, v); r.em = rgb(0xFF2E7E) * (g * 2.2f); }
        if (arm && t < 3) { float s = len(p - arms[p.x > sway ? 1 : 0].sh);
          if (s < .20f + .06f * noise(p * 24.f)) return material(CLOTH, {9, 9, 9}); }
      } else { r.c = rgb(0xE8B48C); r.spec = .2f; }
      break;
    case CLOTH:
      if (z) {
        static const int cc[5] = {0, 0x4E6E96, 0xB4462E, 0x3A4048, 0x7A30A8};
        if (t == 4) return material(SKIN, p);
        float n = fbm(p * 6.f); r.c = rgb(cc[t]) * (.65f + .7f * n); r.spec = .05f;
        if (p.x < 8) {
          float edge = Z.hipY + .10f + .10f * noise(V{p.x * 16, 3, p.z * 16}); if (p.y < edge) return material(SKIN, p);
          float w = len((p - V{.09f, Z.hipY + .36f, .22f}) * V{1, .8f, .7f}); float hole = .115f + .05f * noise(p * 20.f);
          if (t < 3 && w < hole) { float rib = sinf(p.y * 95.f + p.x * 12); r.c = rib > .1f ? rgb(0xD9CDA8) : rgb(0x3E0F14); r.spec = .3f; return r; }
          if (n > .56f) r.c = mix(r.c, rgb(0x3A1214), .6f);
        }
      } else {
        float n = fbm(p * 9.f + V{3,1,2}); int a = C.leader ? 0xA3262A : 0x1F56C4, b = C.leader ? 0xD8433A : 0x3D7BF0, c = C.leader ? 0x6A1620 : 0x15357E;
        r.c = n > .56f ? rgb(b) : (n < .43f ? rgb(c) : rgb(a)); r.spec = .06f;
      }
      break;
    case PANTS:
      if (z) { static const int cc[5] = {0, 0x4A4238, 0x2E3B52, 0x2B2F36, 0x2C2038}; float n = fbm(p * 8.f); r.c = rgb(cc[t]) * (.6f + .8f * n); r.spec = .05f;
        if (t != 3 && p.y < .33f + .10f * noise(V{p.x * 18, 1, p.z * 18})) return material(SKIN, p); }
      else { float n = fbm(p * 9.f); r.c = n > .56f ? rgb(0x46587A) : (n < .43f ? rgb(0x1C2740) : rgb(0x2F3F60)); r.spec = .06f; }
      break;
    case VEST: r.c = rgb(0x39424F) * (.85f + .3f * noise(p * 40.f)); r.spec = .12f; break;
    case PACK: r.c = rgb(0xA08A5C) * (.8f + .35f * noise(p * 30.f)); r.spec = .06f; break;
    case HELM: r.c = C.leader ? (p.y > 1.5f ? rgb(0x26324C) : rgb(0xF0A81E)) : rgb(0x2E72F2); r.c = r.c * (.9f + .2f * noise(p * 9.f)); r.spec = .55f; r.gloss = 40; break;
    case BOOT: r.c = rgb(0x2A2522); r.spec = .3f; r.gloss = 24; break;
    case GLOVE: r.c = rgb(0x23272F); r.spec = .15f; break;
    case GUN: r.c = rgb(0x323844); r.spec = 1.1f; r.gloss = 50; r.metal = .6f; break;
    case STEEL: r.c = rgb(0xA3AFBD); r.spec = 1.4f; r.gloss = 60; r.metal = .7f; if (z) r.c = r.c * (.5f + .6f * fbm(p * 9.f)); break;
    case ACC: r.c = C.kind == "soldier" || C.kind == "weapon" ? rgb(acc[C.weapon]) : rgb(0xF97316); r.spec = .6f; r.gloss = 40; break;
    case GLOW: r.em = C.kind == "barrel" ? rgb(0xFFF08A) * 3.f : C.kind == "lamp" ? rgb(0xFFD79A) * 5.f : rgb(glow[C.weapon]) * 3.2f; r.c = {.1f,.1f,.1f}; break;
    case BRASS: r.c = rgb(0xF0B840); r.spec = 1.4f; r.gloss = 50; r.metal = .8f; break;
    case HAIR: r.c = rgb(0x2A1D14); r.spec = .3f; break;
    case EYE: r.c = {.1f,.05f,0}; r.em = (t == 4 ? rgb(0xFFE23A) : t == 3 ? rgb(0xFF7A1A) : rgb(0xFF3B1F)) * 3.4f; break;
    case BONE: r.c = rgb(0xE9DFC0) * (.7f + .4f * noise(p * 14.f)); r.spec = .4f; r.gloss = 30; break;
    case CLAW: r.c = rgb(0x2B2620); r.spec = .7f; r.gloss = 40; break;
    case ARMOR: { float n = fbm(p * 6.f); r.c = n > .55f ? rgb(0x8A4A22) : rgb(0x5A626E); r.spec = n > .55f ? .15f : 1.0f; r.gloss = 40; r.metal = n > .55f ? 0 : .5f; } break;
    case WOOD: r.c = rgb(0x4B3A2E) * (.6f + .8f * fbm(V{p.x*14, p.y*3, p.z*14})); break;
    case PAINT:
      if (C.kind == "car") { float n = fbm(p * 2.6f); r.c = n > .54f ? rgb(0x6E3A20) : (C.type ? rgb(0x9FA8B2) : rgb(0xA83232)); r.spec = n > .54f ? .1f : .8f; r.gloss = 50; r.c = r.c * (.65f + .6f * fbm(p*9.f)); }
      else { float y = p.y - .55f; bool haz = fabsf(fabsf(y) - .32f) < .07f; r.c = rgb(0xF59E0B); r.spec = .8f; r.gloss = 40;
        if (haz) r.c = fmodf(atan2f(p.z, p.x) * 3.2f + y * 7 + 40, 1.f) < .5f ? rgb(0x16181D) : rgb(0xFFD21E);
        r.c = r.c * (.75f + .45f * fbm(p * 7.f)); }
      break;
    case GLASS: r.c = C.kind == "car" ? rgb(0x141C26) : rgb(0x1B2A3C); r.spec = 1.8f; r.gloss = 90; r.metal = .4f; break;
    case RUBBER: r.c = rgb(0x17181B); r.spec = .1f; break;
    case CONC: r.c = rgb(0x9A9C9E) * (.6f + .6f * fbm(p * 5.f)); r.spec = .05f;
      if (C.kind == "barrier" && p.y > .5f && p.y < .74f) r.c = (fmodf(p.x * 2.4f + p.y * 2.4f + 20, 1.f) < .5f ? rgb(0xD8402E) : rgb(0xE8E4DC)) * (.7f + .4f * fbm(p * 6.f)); break;
    case BAND: r.c = C.kind == "car" ? rgb(0xB01818) : rgb(0xF2C21A); r.spec = .4f; if (C.kind == "car") r.em = rgb(0xFF2010) * .5f; break;
    case DARK: r.c = z ? rgb(0x2A070B) : rgb(0x0C0E12); break;
  }
  return r;
}

static V nrm(V p) {
  const float e = .0018f; float a = map(p + V{e,-e,-e}).d, b = map(p + V{-e,-e,e}).d, c = map(p + V{-e,e,-e}).d, d = map(p + V{e,e,e}).d;
  return norm(V{a - b - c + d, -a - b + c + d, -a + b - c + d});
}
static float shadow(V o, V d) {
  float r = 1, t = .03f;
  for (int i = 0; i < 34 && t < 2.6f; i++) { float h = map(o + d * t).d; if (h < .001f) return 0; r = min(r, 11 * h / t); t += cl(h, .015f, .16f); }
  return ss(0, 1, r);
}
static float ao(V p, V n) {
  float s = 0, w = 1; for (int i = 1; i <= 5; i++) { float h = .035f * i; s += w * (h - map(p + n * h).d); w *= .72f; } return cl(1 - 3.2f * s);
}

int main(int argc, char** argv) {
  if (argc < 14) { fprintf(stderr, "argumen kurang\n"); return 2; }
  // render <out> <kind> <type> <weapon> <leader> <phase> <yaw> <pitch> <w> <h> <unitsH> <cy> <cx>
  const char* out = argv[1]; C.kind = argv[2]; C.type = atoi(argv[3]); C.weapon = atoi(argv[4]); C.leader = atoi(argv[5]);
  C.phase = atof(argv[6]); float yaw = atof(argv[7]) * PI / 180, pit = atof(argv[8]) * PI / 180;
  int W = atoi(argv[9]), Hh = atoi(argv[10]); float U = atof(argv[11]), cy = atof(argv[12]), cx = atof(argv[13]);
  if (C.kind == "soldier") poseSoldier(); if (C.kind == "zombie") poseZombie();
  const int A = 3; std::vector<unsigned char> img(W * Hh * 4);
  V D{0, -sinf(pit), cosf(pit)}, Up{0, cosf(pit), sinf(pit)}, R{1, 0, 0};
  auto toM = [&](V v) { return ry(v, -yaw); };
  V d = toM(D), up = toM(Up), ri = toM(R);
  V L1 = toM(norm({-.55f, .95f, -.55f})), L2 = toM(norm({.45f, .45f, .85f})), L3 = toM(norm({.8f, .25f, -.45f}));
  std::atomic<int> row{0};
  auto work = [&]() {
    for (int y; (y = row++) < Hh;) for (int x = 0; x < W; x++) {
      V acc{0,0,0}; float al = 0;
      for (int s = 0; s < A * A; s++) {
        float u = ((x + (s % A + .5f) / A) / W - .5f) * U * W / Hh + cx, v = (.5f - (y + (s / A + .5f) / A) / Hh) * U + cy;
        V o = ri * u + up * v - d * 6.f; float t = 2.f; H h{1, 0}; bool hit = false;
        for (int i = 0; i < 150 && t < 10.5f; i++) { h = map(o + d * t); if (h.d < .0009f) { hit = true; break; } t += h.d * .82f; }
        if (!hit) continue;
        V p = o + d * t, n = nrm(p); Mat m = material(h.m, p); V vw = d * -1.f;
        float o_ = ao(p, n), k = max(0.f, dot(n, L1)); if (k > 0) k *= shadow(p + n * .006f, L1);
        float hemi = .5f + .5f * n.y, fr = powf(1 - max(0.f, dot(n, vw)), 3.f), back = max(0.f, dot(n, L2)), side = max(0.f, dot(n, L3));
        V lit = V{2.75f,2.55f,2.25f} * k + mix({.20f,.17f,.22f}, {.62f,.72f,.98f}, hemi) * o_ + V{1.5f,.72f,.30f} * (back * .8f * o_) + V{.25f,.35f,.60f} * (side * .7f * o_);
        V c = m.c * lit * (1 - m.metal * .35f);
        V hv = norm(L1 + vw); float sp = powf(max(0.f, dot(n, hv)), m.gloss) * m.spec * (k > 0 ? 1 : .15f);
        V rf = d - n * (2 * dot(d, n)); float env = ss(-.2f, .9f, rf.y);
        c = c + V{1.f,.95f,.85f} * (sp * 1.6f) + mix(V{.08f,.07f,.09f}, V{.55f,.65f,.9f}, env) * (m.metal * .55f * o_) * mix(m.c * 2.f, V{1,1,1}, .4f);
        c = c + V{1.0f,.62f,.34f} * (fr * (.30f + .55f * back) * o_) + m.em;
        auto tm = [](float q) { q *= .92f; return cl((q * (2.51f * q + .03f)) / (q * (2.43f * q + .59f) + .14f)); };
        acc = acc + V{tm(c.x), tm(c.y), tm(c.z)}; al += 1;
      }
      unsigned char* q = &img[(y * W + x) * 4]; if (al > 0) { acc = acc * (1 / al); auto g = [](float v) { return (unsigned char)(powf(cl(v), 1 / 2.2f) * 255 + .5f); }; q[0] = g(acc.x); q[1] = g(acc.y); q[2] = g(acc.z); }
      q[3] = (unsigned char)(al / (A * A) * 255 + .5f);
    }
  };
  int nt = max(1u, std::thread::hardware_concurrency() - 2); std::vector<std::thread> th; for (int i = 0; i < nt; i++) th.emplace_back(work); for (auto& t : th) t.join();
  FILE* f = fopen(out, "wb"); fwrite(img.data(), 1, img.size(), f); fclose(f); return 0;
}
