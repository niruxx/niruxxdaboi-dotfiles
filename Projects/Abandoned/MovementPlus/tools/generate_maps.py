#!/usr/bin/env python3
"""Generates the bundled maps in maps/ (Valve 220 .map format, TrenchBroom-ready).

The output is ordinary TrenchBroom maps: open and edit them freely. Re-running
this script overwrites them, so once you start hand-editing a map, stop
regenerating it (or remove it from MAPS below).

Also writes tests/map_routes.json, the routes the test bots follow to prove
every stage of every map can be completed.

    python tools/generate_maps.py
"""
import itertools
import json
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Player physics used for layout (CS:GO values, see src/core/move_config.gd).
JUMP_IMPULSE = 301.993377
GRAVITY = 800.0


# --- geometry ---------------------------------------------------------------

def _sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def _dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def _cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _faces(verts):
    """Outward-wound point triples (plus unit normal) for each face of a convex hull."""
    out, seen = [], set()
    for a, b, c in itertools.combinations(verts, 3):
        n = _cross(_sub(a, c), _sub(a, b))  # Quake/Godot plane normal for (a, b, c)
        if _dot(n, n) < 1e-6:
            continue
        d = _dot(n, a)
        side = [_dot(n, v) - d for v in verts]
        if all(s <= 1e-6 for s in side):
            tri = (a, b, c)
        elif all(s >= -1e-6 for s in side):
            tri, n, d = (a, c, b), (-n[0], -n[1], -n[2]), -d
        else:
            continue
        ln = math.sqrt(_dot(n, n))
        key = (round(n[0] / ln, 4), round(n[1] / ln, 4), round(n[2] / ln, 4), round(d / ln, 2))
        if key not in seen:
            seen.add(key)
            out.append((tri, (n[0] / ln, n[1] / ln, n[2] / ln)))
    return out


def _uv_axes(n):
    axis = max(range(3), key=lambda i: abs(n[i]))
    if axis == 2:
        return (1, 0, 0), (0, -1, 0)
    if axis == 0:
        return (0, 1, 0), (0, 0, -1)
    return (1, 0, 0), (0, 0, -1)


def _brush_text(verts, tex):
    lines = ["{"]
    for tri, n in _faces(verts):
        u, v = _uv_axes(n)
        pts = " ".join("( %g %g %g )" % p for p in tri)
        lines.append("%s %s [ %d %d %d 0 ] [ %d %d %d 0 ] 0 1 1" % (pts, tex, *u, *v))
    lines.append("}")
    return "\n".join(lines)


class Frame:
    """Local -> world transform: yaw in 90 degree steps, then a translation.

    Stages are laid out in local space travelling along +x; frames place them.
    """

    def __init__(self, ox=0, oy=0, oz=0, yaw=0):
        assert yaw % 90 == 0
        self.o, self.yaw = (ox, oy, oz), yaw % 360

    def p(self, x, y, z):
        x, y = {0: (x, y), 90: (-y, x), 180: (-x, -y), 270: (y, -x)}[self.yaw]
        return (round(x + self.o[0], 3), round(y + self.o[1], 3), round(z + self.o[2], 3))

    def angle(self, a):
        return (a + self.yaw) % 360


class Map:
    def __init__(self, **worldspawn):
        self.ws = {"classname": "worldspawn", "mapversion": "220",
                   "_tb_textures": "textures/dev;textures/theme;textures/special", **worldspawn}
        self.world = []
        self.entities = []

    # Brushes (local coords through a frame) ---------------------------------

    def box(self, f, x0, y0, z0, x1, y1, z1, tex="theme/platform", into=None):
        verts = [f.p(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        (self.world if into is None else into).append(_brush_text(verts, tex))

    def ramp(self, f, x0, x1, yc, half, apex_z, height, drop=0, tex="theme/ramp_cyan", sides="both"):
        """Surf ramp running along +x. The apex is at (yc, apex_z) at x0 and the
        whole ramp sinks by `drop` at x1, so riding it builds speed."""
        cross = {"both": [(yc - half, -height), (yc + half, -height), (yc, 0)],
                 "right": [(yc - half, -height), (yc, -height), (yc, 0)],
                 "left": [(yc, -height), (yc + half, -height), (yc, 0)]}[sides]
        verts = [f.p(x, y, apex_z + dz - (drop if x == x1 else 0)) for x in (x0, x1) for (y, dz) in cross]
        self.world.append(_brush_text(verts, tex))

    def block(self, f, cx, cy, size, top, tex="theme/block", thick=48):
        h = size / 2
        self.box(f, cx - h, cy - h, top - thick, cx + h, cy + h, top, tex)

    # Entities ----------------------------------------------------------------

    def point(self, f, classname, x, y, z, angle=0, **props):
        o = f.p(x, y, z)
        self.entities.append({"classname": classname, "origin": "%g %g %g" % o,
                              "angle": "%g" % f.angle(angle), **props})

    def trigger(self, f, classname, x0, y0, z0, x1, y1, z1, **props):
        brushes = []
        self.box(f, x0, y0, z0, x1, y1, z1, "special/trigger", into=brushes)
        self.entities.append({"classname": classname, **props, "_brushes": brushes})

    def write(self, path):
        def ent(props):
            brushes = props.pop("_brushes", [])
            body = "\n".join('"%s" "%s"' % kv for kv in props.items())
            return "{\n%s\n%s}" % (body, "".join(b + "\n" for b in brushes))
        with open(path, "w", newline="\n") as fh:
            fh.write("// Game: MovementPlus\n// Format: Valve\n")
            fh.write("// Generated by tools/generate_maps.py\n")
            for i, e in enumerate([dict(self.ws, _brushes=self.world)] + self.entities):
                fh.write("// entity %d\n%s\n" % (i, ent(dict(e))))


# --- reusable pieces -----------------------------------------------------------

ROOM_LEN, ROOM_HALF, ROOM_H = 640, 448, 320


def start_room(m, f, dest, *, spawn=False, timer=False, tex="theme/start", pitch=0, spawn_x=-ROOM_LEN + 192):
    """Walled spawn room, open toward +x. Floor top is local z=0."""
    m.box(f, -ROOM_LEN, -ROOM_HALF, -64, 0, ROOM_HALF, 0, tex)
    m.box(f, -ROOM_LEN - 32, -ROOM_HALF - 32, -64, -ROOM_LEN, ROOM_HALF + 32, ROOM_H, "theme/wall")
    for s in (-1, 1):
        y0, y1 = sorted((s * ROOM_HALF, s * (ROOM_HALF + 32)))
        m.box(f, -ROOM_LEN - 32, y0, -64, 0, y1, ROOM_H, "theme/wall")
    m.box(f, -ROOM_LEN - 32, -ROOM_HALF - 32, ROOM_H, 0, ROOM_HALF + 32, ROOM_H + 32, "theme/wall")
    # Doorway trim.
    m.box(f, -16, -ROOM_HALF - 32, ROOM_H - 64, 16, ROOM_HALF + 32, ROOM_H, "theme/trim")
    look = {"angles": "%g %g 0" % (pitch, f.angle(0))} if pitch else {}
    m.point(f, "info_teleport_destination", spawn_x, 0, 0, 0, targetname=dest, **look)
    if spawn:
        m.point(f, "info_player_start", spawn_x, 0, 0, 0, **look)
    if timer:
        m.trigger(f, "trigger_timer_start", -ROOM_LEN, -ROOM_HALF, 0, 0, ROOM_HALF, ROOM_H)


def finish_area(m, f, x0, top, length=3072, half=1536):
    """Big landing pad with back wall and a checkered finish line at x0."""
    m.box(f, x0, -half, top - 64, x0 + length, half, top, "theme/platform")
    m.box(f, x0, -half, top - 63, x0 + 256, half, top + 1, "theme/finish")
    m.box(f, x0 + length, -half, top - 64, x0 + length + 64, half, top + 768, "theme/wall")
    for s in (-1, 1):
        y0, y1 = sorted((s * half, s * (half + 64)))
        m.box(f, x0, y0, top - 64, x0 + length + 64, y1, top + 384, "theme/wall")
    m.trigger(f, "trigger_timer_end", x0, -half, top, x0 + length, half, top + 1024)


def pillar(m, f, x, y, z0, z1, size=128, tex="theme/trim"):
    m.box(f, x - size / 2, y - size / 2, z0, x + size / 2, y + size / 2, z1, tex)


# --- surf --------------------------------------------------------------------

RAMP_TEXTURES = ["theme/ramp_cyan", "theme/ramp_magenta", "theme/ramp_orange", "theme/ramp_lime"]


def chain_ramps(specs, x=192, apex=-96, yc=256, drop_ratio=1 / 6):
    """Ramps in a line with gap transfers. Each next ramp starts low enough that
    even a slow player (about 600 u/s) falling across the gap lands on its face
    instead of hitting its front end."""
    ramps = []
    for length, gap, half, height in specs:
        drop = int(length * drop_ratio)
        ramps.append(dict(x0=x, x1=x + length, yc=yc, half=half, apex_z=apex, height=height, drop=drop))
        t = gap / 600.0
        fall = 250.0 * t + 0.5 * GRAVITY * t * t
        x += length + gap
        apex -= drop + int(fall) + 160
    return ramps


def surf_stage(m, f, n, ramps, *, first=False, last=False, next_dest=None, side="left"):
    """One surf stage travelling +x. ramps: dicts for Map.ramp (local coords).
    Returns the route entry for the test bot."""
    dest = "stage%d" % n
    # Spawn looking down at the first ramp.
    start_room(m, f, dest, spawn=first, timer=first, pitch=22, spawn_x=-160)
    for i, r in enumerate(ramps):
        m.ramp(f, tex=RAMP_TEXTURES[(n + i) % len(RAMP_TEXTURES)], **r)
    end_x = max(r["x1"] for r in ramps)
    lowest = min(r["apex_z"] - r["height"] - r.get("drop", 0) for r in ramps)
    widest = max(abs(r["yc"]) + r["half"] for r in ramps) + 512
    # Decorative pillars along the sides, well clear of the ramps.
    for x in range(1024, end_x, 2048):
        for s in (-1, 1):
            pillar(m, f, x, s * (widest + 256), lowest - 512, 512)
    # Falling off sends you back to this stage's start.
    m.trigger(f, "trigger_teleport", -ROOM_LEN, -widest - 512, lowest - 1024, end_x + 4096, widest + 512,
              lowest - 384, target=dest)
    if last:
        finish_area(m, f, end_x + 512, lowest - 128)
    else:
        m.trigger(f, "trigger_teleport", end_x + 128, -widest - 512, lowest - 384, end_x + 384, widest + 512,
                  2048, target=next_dest)
    return {"dest": dest, "yaw": f.angle(0), "side": side, "next": "finish" if last else next_dest,
            "drop_ratio": max(r.get("drop", 0) / (r["x1"] - r["x0"]) for r in ramps)}


def surf_aurora():
    m = Map(message="Aurora", _author="MovementPlus", _mode="surf", _difficulty="1", _sky="sunset",
            _description="Three gentle stages to learn surfing. Hold the strafe key toward the ramp's peak.")
    routes = []
    stages = [
        [dict(x0=192, x1=6336, yc=256, half=576, apex_z=-96, height=704, drop=768)],
        chain_ramps([(4096, 384, 576, 704), (4096, 0, 640, 800)], drop_ratio=1 / 8),
        [dict(x0=192, x1=8384, yc=256, half=640, apex_z=-96, height=800, drop=1280)],
    ]
    for i, ramps in enumerate(stages):
        f = Frame(0, i * 8192, 4096)
        routes.append(surf_stage(m, f, i + 1, ramps, first=i == 0, last=i == len(stages) - 1,
                                 next_dest="stage%d" % (i + 2)))
    return m, routes


def surf_cascade():
    m = Map(message="Cascade", _author="MovementPlus", _mode="surf", _difficulty="3", _sky="dusk",
            _description="One long linear run: five ramps, four gap transfers, no checkpoints.")
    f = Frame(0, 0, 6144)
    ramps = chain_ramps([(3072, 448, 576, 704), (3584, 512, 576, 704), (3072, 576, 640, 800),
                         (4096, 640, 640, 800), (5120, 0, 704, 896)])
    route = surf_stage(m, f, 1, ramps, first=True, last=True)
    return m, [route]


# --- bhop --------------------------------------------------------------------

def bhop_stage(m, f, n, blocks, *, first=False, last=False, next_dest=None, end_top=None, size=160):
    """Blocks: (x, y, top) in local coords. Returns the route for the test bot."""
    dest = "stage%d" % n
    start_room(m, f, dest, spawn=first, timer=first)
    textures = ["theme/block", "theme/block_alt"]
    for i, (x, y, top) in enumerate(blocks):
        m.block(f, x, y, size, top, textures[i % 2])
    end_x = blocks[-1][0] + size // 2 + 192
    end_top = blocks[-1][2] if end_top is None else end_top
    lowest = min(b[2] for b in blocks + [(0, 0, 0)])
    width = max(abs(b[1]) for b in blocks) + 1024
    m.box(f, end_x, -512, end_top - 64, end_x + 768, 512, end_top, "theme/platform")
    m.trigger(f, "trigger_teleport", -ROOM_LEN, -width, lowest - 1024, end_x + 1024, width, lowest - 128,
              target=dest)
    if last:
        m.box(f, end_x + 768, -512, end_top - 64, end_x + 832, 512, end_top + 512, "theme/wall")
        m.box(f, end_x, -512, end_top - 63, end_x + 192, 512, end_top + 1, "theme/finish")
        m.trigger(f, "trigger_timer_end", end_x, -512, end_top, end_x + 768, 512, end_top + 512)
    else:
        m.trigger(f, "trigger_teleport", end_x + 384, -512, end_top, end_x + 768, 512, end_top + 512,
                  target=next_dest)
    points = [f.p(x, y, top) for x, y, top in blocks] + [f.p(end_x + 512, 0, end_top)]
    return {"dest": dest, "yaw": f.angle(0), "waypoints": points, "next": "finish" if last else next_dest}


def bhop_steps():
    m = Map(message="Steps", _author="MovementPlus", _mode="bhop", _difficulty="1", _sky="day",
            _description="Learn to bunnyhop: a straight line, a zigzag and a climb. Hold jump, strafe to steer.")
    def line(count, first=192, gap=224, grow=8, y=lambda i: 0, z=lambda i: 0):
        blocks, x = [], first
        for i in range(count):
            blocks.append((x, y(i), z(i)))
            x += gap + grow * i
        return blocks
    stages = [
        line(10),
        line(12, gap=208, y=lambda i: 0 if i in (0, 11) else (96 if i % 2 else -96)),
        line(12, gap=208, grow=4, z=lambda i: 24 * (i + 1)),
    ]
    routes = []
    for i, blocks in enumerate(stages):
        f = Frame(0, i * 6144, 1024)
        routes.append(bhop_stage(m, f, i + 1, blocks, first=i == 0, last=i == len(stages) - 1,
                                 next_dest="stage%d" % (i + 2)))
    return m, routes


def bhop_spire():
    m = Map(message="Spire", _author="MovementPlus", _mode="bhop", _difficulty="3", _sky="sunset",
            _description="Hop a spiral around the tower. A checkpoint waits halfway up.")
    routes = []
    radius, rise, size = 768, 24, 176
    # Angle along the circle for each block; gaps widen as you build speed.
    angles = [12, 26, 42, 60, 80, 102, 125, 148, 171, 194, 217, 240]
    climb = rise * (len(angles) + 1)
    stage2_base = climb + 640  # high enough that stage 1 can never touch stage 2
    tower_top = stage2_base + climb + 512
    for stage, (base, oy, yaw) in enumerate([(0, radius, 0), (stage2_base, -radius, 180)]):
        # Local space: start room door at the origin facing +x, tangent to a circle
        # centred on the tower at (0, -radius); the spiral curves to the right.
        f = Frame(0, oy, 1024 + base, yaw)
        dest = "stage%d" % (stage + 1)
        start_room(m, f, dest, spawn=stage == 0, timer=stage == 0,
                   tex="theme/start" if stage == 0 else "theme/platform")

        def on_circle(deg):
            a = math.radians(deg)
            return round(radius * math.sin(a)), round(-radius + radius * math.cos(a))

        blocks = [(*on_circle(deg), rise * (i + 1)) for i, deg in enumerate(angles)]
        for i, (x, y, top) in enumerate(blocks):
            m.block(f, x, y, size, top, ["theme/block", "theme/block_alt"][i % 2])
        lx, ly = on_circle(265)
        m.box(f, lx - 192, ly - 192, climb - 64, lx + 192, ly + 192, climb, "theme/platform")
        waypoints = [f.p(*b) for b in blocks] + [f.p(lx, ly, climb)]
        # A slab just under this stage's blocks: falling resets to this stage only.
        m.trigger(f, "trigger_teleport", -ROOM_LEN, -2 * radius - 512, -560, radius + 512, ROOM_HALF + 512, -160,
                  target=dest)
        if stage == 0:
            m.trigger(f, "trigger_teleport", lx - 192, ly - 192, climb, lx + 192, ly + 192, climb + 256,
                      target="stage2")
        else:
            m.box(f, lx - 192, ly - 191, climb - 63, lx - 96, ly + 191, climb + 1, "theme/finish")
            m.trigger(f, "trigger_timer_end", lx - 192, ly - 192, climb, lx + 192, ly + 192, climb + 256)
        routes.append({"dest": dest, "yaw": f.angle(0), "waypoints": waypoints,
                       "next": "stage2" if stage == 0 else "finish"})
    # The tower everything spirals around.
    ft = Frame(0, 0, 1024)
    m.box(ft, -256, -256, -1024, 256, 256, tower_top, "theme/wall")
    m.box(ft, -320, -320, tower_top, 320, 320, tower_top + 64, "theme/trim")
    return m, routes


# --- dev playground ----------------------------------------------------------

def dev_playground():
    m = Map(message="Dev Playground", _author="MovementPlus", _mode="surf", _difficulty="0", _sky="day",
            _description="Test area: stairs, a walkable slope, a surf ramp and a bhop lane.")
    f = Frame()
    m.box(f, -1024, -1024, 960, 1024, 1024, 1024, "dev/grey")
    for i in range(4):
        m.box(f, -256 + i * 32, 600, 1024, 64, 900, 1024 + 18 * (i + 1), "dev/dark")
    m.world.append(_brush_text([(-512, -900, 1024), (-256, -900, 1024), (-256, -900, 1172),
                                (-512, -600, 1024), (-256, -600, 1024), (-256, -600, 1172)], "dev/dark"))
    m.ramp(f, 1280, 6400, 0, 512, 896, 768, tex="dev/blue")
    m.box(f, 6656, -1024, 192, 7680, 1024, 256, "dev/green")
    for i in range(8):
        m.box(f, -128, 1216 + i * 288, 960, 128, 1344 + i * 288, 1024, "dev/orange")
    m.point(f, "info_player_start", -768, 0, 1024)
    m.point(f, "info_teleport_destination", -768, 0, 1024, targetname="start")
    m.trigger(f, "trigger_timer_start", -1024, -1024, 1024, -512, 1024, 1152)
    m.trigger(f, "trigger_timer_end", 6656, -1024, 256, 7680, 1024, 384)
    m.trigger(f, "trigger_teleport", -2048, -4096, -256, 8192, 4096, -128, target="start")
    return m, []


MAPS = {
    "surf_aurora": surf_aurora,
    "surf_cascade": surf_cascade,
    "bhop_steps": bhop_steps,
    "bhop_spire": bhop_spire,
    "dev_playground": dev_playground,
}


def main():
    routes = {}
    for name, build in MAPS.items():
        m, map_routes = build()
        path = os.path.join(ROOT, "maps", name + ".map")
        m.write(path)
        mode = m.ws["_mode"]
        if map_routes:
            routes["res://maps/%s.map" % name] = {"mode": mode, "stages": map_routes}
        print("wrote", os.path.relpath(path, ROOT))
    with open(os.path.join(ROOT, "tests", "map_routes.json"), "w", newline="\n") as fh:
        json.dump(routes, fh, indent=1)


if __name__ == "__main__":
    main()
