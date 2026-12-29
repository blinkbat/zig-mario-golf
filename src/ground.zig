const std = @import("std");
const m = @import("mathx.zig");
const plates = @import("plate.zig");

/// One world unit is one yard. A hole runs from its tee toward -Z.
pub const feet = 3;
pub const inches = 12 * feet;

pub const Node = struct { x: f32, z: f32, r: f32 };
/// A chain of tapered discs.
pub const Blob = []const Node;
pub const Bump = struct { x: f32, z: f32, r: f32, h: f32 };
pub const TreeKind = enum { oak, pine, birch };
pub const Building = struct {
    kind: Kind,
    x: f32,
    z: f32,
    pub const Kind = enum { clubhouse, booth, bench, barrel, sign, lamp, mushroom };
    /// Half footprint on X and Z.
    pub fn half(k: Kind) [2]f32 {
        return switch (k) {
            .clubhouse => .{ 9, 4.6 },
            .booth => .{ 1.5, 1.0 },
            .bench => .{ 1.1, 0.4 },
            .barrel => .{ 0.45, 0.45 },
            .sign => .{ 0.25, 0.25 },
            .lamp => .{ 0.2, 0.2 },
            .mushroom => .{ 0.5, 0.5 },
        };
    }
    /// How far the roof reaches past the walls once it has slumped.
    pub fn eaves(k: Kind) f32 {
        return switch (k) {
            .clubhouse => 1.8,
            .booth => 0.5,
            else => 0,
        };
    }
    fn covers(b: Building, x: f32, z: f32, room: f32) bool {
        const h = half(b.kind);
        const over = eaves(b.kind);
        const dx = @abs(x - b.x);
        const dz = z - b.z;
        if (dx < h[0] + over + room and @abs(dz) < h[1] + room + @as(f32, if (dz < 0) over else 0)) return true;
        const step = porch(b.kind) orelse return false;
        return dx < step[0] + room and dz > 0 and dz < h[1] + step[1] + room;
    }
    /// Half width, and how far it stands out from the front wall.
    fn porch(k: Kind) ?[2]f32 {
        return if (k == .clubhouse) .{ 2.4, 2.2 } else null;
    }
    /// The edges that hide whoever stands behind, as Z from the middle and height.
    pub fn skyline(k: Kind) []const [2]f32 {
        return switch (k) {
            .clubhouse => &.{ .{ -6.35, 5.3 }, .{ -1.85, 12.5 } },
            .booth => &.{ .{ -1.5, 2.7 }, .{ 0, 3.4 } },
            else => &.{},
        };
    }
};
/// Something impossible to stand on a hole. `size` scales it, and yaw 0 faces back up the hole.
pub const Monument = struct {
    kind: Kind,
    x: f32,
    z: f32,
    yaw: f32 = 0,
    size: f32 = 1,
    pub const Kind = enum { milkmaid, pail, bell, clock };
    pub const Solid = struct {
        x: f32 = 0,
        z: f32 = 0,
        radius: f32,
        height: f32,

        pub fn placed(s: Solid, o: Monument) Solid {
            const foot = o.place(m.v3(s.x, 0, s.z));
            return .{ .x = o.x + foot.x, .z = o.z + foot.z, .radius = s.radius * o.size, .height = s.height * o.size };
        }
    };
    pub fn solids(kind: Kind) []const Solid {
        return switch (kind) {
            .bell => &.{.{ .radius = 7.2, .height = 19 }},
            .clock => &.{.{ .radius = 5.4, .height = 21 }},
            .milkmaid => &.{.{ .radius = 5.4, .height = 22 }},
            .pail => &.{.{ .radius = 0.42, .height = 0.8 }},
        };
    }
    /// Turns a point of the monument into the world, relative to its foot.
    pub fn place(o: Monument, p: m.Vec3) m.Vec3 {
        const c = @cos(o.yaw) * o.size;
        const s = @sin(o.yaw) * o.size;
        return m.v3(p.x * c - p.z * s, p.y * o.size, p.x * s + p.z * c);
    }
};
pub const Grove = struct { kind: TreeKind, blob: Blob, spacing: f32 = 11 };

pub const Layout = struct {
    name: [:0]const u8,
    par: u8 = 0,
    indoor: bool = false,
    tee: [2]f32,
    pin: [2]f32,
    bounds: Blob,
    fairway: []const Blob = &.{},
    green: []const Blob = &.{},
    bunkers: []const Blob = &.{},
    water: []const Blob = &.{},
    paths: []const Blob = &.{},
    bumps: []const Bump = &.{},
    groves: []const Grove = &.{},
    tree_size: f32 = 1,
    /// The one tree in the outlier ink, standing alone.
    lone_tree: ?[2]f32 = null,
    buildings: []const Building = &.{},
    monuments: []const Monument = &.{},
    plate: *const plates.Plate = &plates.rose,
    roll: f32 = 1.2,
    /// Rise per yard along +X and +Z.
    tilt: [2]f32 = .{ 0, 0 },
    water_y: f32 = -2,
    wind: f32 = 0,
    seed: u32,

    pub fn yards(l: *const Layout) f32 {
        return std.math.hypot(l.pin[0] - l.tee[0], l.pin[1] - l.tee[1]);
    }
};

/// The open floor of the clubhouse, wall to wall.
pub const lounge = struct {
    pub const half = 7.8;
    pub const back = -2.7;
    pub const front = 4.3;
};

pub const Surface = enum {
    tee,
    fairway,
    fringe,
    green,
    rough,
    deep,
    bunker,
    water,
    path,

    pub const Feel = struct { bounce: f32, grip: f32, drag: f32, lie: [2]f32, meet: f32, name: [:0]const u8 };
    pub fn feel(s: Surface) Feel {
        return switch (s) {
            .tee => .{ .bounce = 0.34, .grip = 0.44, .drag = 5.6, .lie = .{ 1, 1 }, .meet = 1, .name = "Tee" },
            .fairway => .{ .bounce = 0.34, .grip = 0.44, .drag = 5.6, .lie = .{ 0.98, 1 }, .meet = 1, .name = "Fairway" },
            .fringe => .{ .bounce = 0.28, .grip = 0.50, .drag = 3.2, .lie = .{ 0.97, 1 }, .meet = 1, .name = "Fringe" },
            .green => .{ .bounce = 0.28, .grip = 0.56, .drag = 0.95, .lie = .{ 1, 1 }, .meet = 1, .name = "Green" },
            .rough => .{ .bounce = 0.22, .grip = 0.48, .drag = 8, .lie = .{ 0.80, 0.90 }, .meet = 0.8, .name = "Rough" },
            .deep => .{ .bounce = 0.14, .grip = 0.62, .drag = 13, .lie = .{ 0.60, 0.80 }, .meet = 0.62, .name = "Deep rough" },
            .bunker => .{ .bounce = 0.05, .grip = 0.82, .drag = 22, .lie = .{ 0.70, 0.85 }, .meet = 0.62, .name = "Bunker" },
            .water => .{ .bounce = 0, .grip = 1, .drag = 30, .lie = .{ 0, 0 }, .meet = 0, .name = "Water" },
            .path => .{ .bounce = 0.52, .grip = 0.14, .drag = 2.4, .lie = .{ 0.90, 1 }, .meet = 0.85, .name = "Path" },
        };
    }
};

pub const Tree = struct {
    base: m.Vec3,
    size: f32,
    kind: TreeKind,
    turn: f32,
    lone: bool = false,

    pub const Form = struct { trunk: f32, crown_y: f32, crown_r: f32, crown_h: f32 };
    /// Yards at size 1; art and collision both read it.
    pub fn form(kind: TreeKind) Form {
        return switch (kind) {
            .oak => .{ .trunk = 0.55, .crown_y = 8.6, .crown_r = 4.6, .crown_h = 4.0 },
            .pine => .{ .trunk = 0.42, .crown_y = 8.8, .crown_r = 3.0, .crown_h = 6.6 },
            .birch => .{ .trunk = 0.28, .crown_y = 8.4, .crown_r = 2.8, .crown_h = 4.4 },
        };
    }
};

pub const Channel = enum { fairway, green, bunker, water, path, bounds, tee };
const channels = std.enums.values(Channel).len;
const margin: f32 = 62;
pub const slope_step = 0.6;
pub const fringe_width = 1.6;
pub const fairway_rough = 16;
pub const green_rough = 14;
pub const tee_half = m.v3(3.2, 0, 4.6);

pub const Ground = struct {
    alloc: std.mem.Allocator,
    layout: *const Layout,
    x0: f32,
    z0: f32,
    w: usize,
    d: usize,
    height: []f32,
    dist: [channels][]f32,
    trees: []Tree,

    pub fn init(alloc: std.mem.Allocator, layout: *const Layout) !Ground {
        const lo, const hi = boundsOf(layout.bounds);
        var g = Ground{
            .alloc = alloc,
            .layout = layout,
            .x0 = @floor(lo[0] - margin),
            .z0 = @floor(lo[1] - margin),
            .w = @intFromFloat(@ceil(hi[0] - lo[0] + 2 * margin)),
            .d = @intFromFloat(@ceil(hi[1] - lo[1] + 2 * margin)),
            .height = undefined,
            .dist = .{&.{}} ** channels,
            .trees = &.{},
        };
        g.height = try alloc.alloc(f32, g.w * g.d);
        errdefer g.deinit();
        for (&g.dist) |*c| c.* = try alloc.alloc(f32, g.w * g.d);
        for (0..g.d) |j| for (0..g.w) |i| {
            const x = g.x0 + @as(f32, @floatFromInt(i));
            const z = g.z0 + @as(f32, @floatFromInt(j));
            const at = j * g.w + i;
            inline for (comptime std.enums.values(Channel)) |c| g.dist[@intFromEnum(c)][at] = authored(layout, c, x, z);
        };
        const tee_y = base(layout, layout.tee[0], layout.tee[1]) + 0.5;
        const pin_y = base(layout, layout.pin[0], layout.pin[1]) + 0.6;
        for (0..g.d) |j| for (0..g.w) |i| {
            const x = g.x0 + @as(f32, @floatFromInt(i));
            const z = g.z0 + @as(f32, @floatFromInt(j));
            const at = j * g.w + i;
            g.height[at] = shaped(layout, &g, at, x, z, tee_y, pin_y);
        };
        g.trees = try plant(alloc, &g);
        return g;
    }

    pub fn deinit(g: *Ground) void {
        g.alloc.free(g.height);
        for (g.dist) |c| g.alloc.free(c);
        g.alloc.free(g.trees);
    }

    fn sample(g: *const Ground, grid: []const f32, x: f32, z: f32) f32 {
        const fx = m.clamp(x - g.x0, 0, @as(f32, @floatFromInt(g.w)) - 1.001);
        const fz = m.clamp(z - g.z0, 0, @as(f32, @floatFromInt(g.d)) - 1.001);
        const i: usize = @intFromFloat(fx);
        const j: usize = @intFromFloat(fz);
        const u = fx - @floor(fx);
        const v = fz - @floor(fz);
        const at = j * g.w + i;
        return m.lerp(m.lerp(grid[at], grid[at + 1], u), m.lerp(grid[at + g.w], grid[at + g.w + 1], u), v);
    }

    /// Yards to the edge of a surface; negative inside it.
    pub fn edge(g: *const Ground, c: Channel, x: f32, z: f32) f32 {
        return g.sample(g.dist[@intFromEnum(c)], x, z);
    }
    pub fn heightAt(g: *const Ground, x: f32, z: f32) f32 {
        return g.sample(g.height, x, z);
    }
    pub fn seat(g: *const Ground, x: f32, z: f32) m.Vec3 {
        return m.v3(x, g.heightAt(x, z), z);
    }
    pub fn pin(g: *const Ground) m.Vec3 {
        return g.seat(g.layout.pin[0], g.layout.pin[1]);
    }
    pub fn tee(g: *const Ground) m.Vec3 {
        return g.seat(g.layout.tee[0], g.layout.tee[1]);
    }
    /// The toadstool on the left (-1) or right (1) of the tee.
    pub fn marker(g: *const Ground, side: f32) m.Vec3 {
        return g.seat(g.layout.tee[0] + side * 2.6, g.layout.tee[1] - 0.6);
    }
    /// Rise per yard along X and Z.
    pub fn slope(g: *const Ground, x: f32, z: f32) [2]f32 {
        const e = slope_step;
        return .{
            (g.heightAt(x + e, z) - g.heightAt(x - e, z)) / (2 * e),
            (g.heightAt(x, z + e) - g.heightAt(x, z - e)) / (2 * e),
        };
    }
    pub fn normal(g: *const Ground, x: f32, z: f32) m.Vec3 {
        const s = g.slope(x, z);
        return m.norm(m.v3(-s[0], 1, -s[1]));
    }
    pub fn submerged(g: *const Ground, height: f32) bool {
        return g.layout.water.len != 0 and height < g.layout.water_y;
    }
    pub fn surface(g: *const Ground, x: f32, z: f32) Surface {
        if (g.submerged(g.heightAt(x, z))) return .water;
        if (g.edge(.bunker, x, z) < 0) return .bunker;
        const green = g.edge(.green, x, z);
        if (green < 0) return .green;
        if (green < fringe_width) return .fringe;
        if (g.edge(.path, x, z) < 0) return .path;
        if (g.edge(.tee, x, z) < 0) return .tee;
        const fairway = g.edge(.fairway, x, z);
        if (fairway < 0) return .fairway;
        return if (fairway < fairway_rough or green < green_rough) .rough else .deep;
    }
    pub fn obstructed(g: *const Ground, x: f32, z: f32, room: f32) bool {
        if (g.layout.indoor) return @abs(x) + room > lounge.half or z - room < lounge.back or z + room > lounge.front;
        for (g.layout.buildings) |b| if (b.covers(x, z, room)) return true;
        for (g.trees) |t| if (std.math.hypot(x - t.base.x, z - t.base.z) < Tree.form(t.kind).trunk * t.size + room) return true;
        for (g.layout.monuments) |o| for (Monument.solids(o.kind)) |s| {
            const solid = s.placed(o);
            if (std.math.hypot(x - solid.x, z - solid.z) < solid.radius + room) return true;
        };
        return false;
    }
    pub fn out(g: *const Ground, x: f32, z: f32) bool {
        return g.edge(.bounds, x, z) > 0;
    }
};

pub fn boundsOf(blob: Blob) struct { [2]f32, [2]f32 } {
    var lo = [2]f32{ 1e9, 1e9 };
    var hi = [2]f32{ -1e9, -1e9 };
    for (blob) |n| {
        lo = .{ @min(lo[0], n.x - n.r), @min(lo[1], n.z - n.r) };
        hi = .{ @max(hi[0], n.x + n.r), @max(hi[1], n.z + n.r) };
    }
    return .{ lo, hi };
}

fn chain(blob: Blob, x: f32, z: f32) f32 {
    var best: f32 = 1e9;
    for (blob, 0..) |a, i| {
        const b = blob[@min(i + 1, blob.len - 1)];
        const dx = b.x - a.x;
        const dz = b.z - a.z;
        const l2 = dx * dx + dz * dz;
        const t = if (l2 < 1e-6) 0 else m.clamp(((x - a.x) * dx + (z - a.z) * dz) / l2, 0, 1);
        best = @min(best, std.math.hypot(x - a.x - dx * t, z - a.z - dz * t) - m.lerp(a.r, b.r, t));
    }
    return best;
}

fn nearest(blobs: []const Blob, x: f32, z: f32) f32 {
    var best: f32 = 1e3;
    for (blobs) |b| best = @min(best, chain(b, x, z));
    return best;
}

fn authored(l: *const Layout, comptime c: Channel, x: f32, z: f32) f32 {
    const wobble = struct {
        fn at(px: f32, pz: f32, size: f32, seed: u32) f32 {
            return m.noise(px / size, pz / size, seed);
        }
    }.at;
    return switch (c) {
        .fairway => nearest(l.fairway, x, z) + 2.4 * wobble(x, z, 17, l.seed),
        .green => nearest(l.green, x, z) + 0.7 * wobble(x, z, 7, l.seed + 1),
        .bunker => nearest(l.bunkers, x, z) + 0.7 * wobble(x, z, 4, l.seed + 2),
        .water => nearest(l.water, x, z) + 1.3 * wobble(x, z, 9, l.seed + 3),
        .path => nearest(l.paths, x, z) + 0.35 * wobble(x, z, 4, l.seed + 4),
        .bounds => chain(l.bounds, x, z) + 5 * wobble(x, z, 26, l.seed + 5),
        .tee => @max(@abs(x - l.tee[0]) - tee_half.x, @abs(z - l.tee[1]) - tee_half.z),
    };
}

fn base(l: *const Layout, x: f32, z: f32) f32 {
    var h = l.roll * (m.noise(x / 48, z / 48, l.seed + 9) + 0.4 * m.noise(x / 21, z / 21, l.seed + 10));
    for (l.bumps) |b| {
        const d2 = ((x - b.x) * (x - b.x) + (z - b.z) * (z - b.z)) / (b.r * b.r);
        h += b.h * @exp(-d2 * 1.6);
    }
    return h;
}

const bank = 0.45;
fn shaped(l: *const Layout, g: *const Ground, at: usize, x: f32, z: f32, tee_y: f32, pin_y: f32) f32 {
    const d = struct {
        fn of(gr: *const Ground, c: Channel, i: usize) f32 {
            return gr.dist[@intFromEnum(c)][i];
        }
    }.of;
    const away = d(g, .bounds, at);
    if (l.indoor) return 0;
    var h = base(l, x, z) + m.smoothstep(-6, 50, away) * (4 + 3 * m.noise(x / 30, z / 30, l.seed + 11));
    h += 0.12 * m.noise(x / 5, z / 5, l.seed + 12) * m.smoothstep(-2, 6, d(g, .fairway, at));
    if (l.green.len > 0) {
        const surface = pin_y + (x - l.pin[0]) * l.tilt[0] + (z - l.pin[1]) * l.tilt[1] + 0.14 * m.noise(x / 9, z / 9, l.seed + 13);
        h = m.lerp(surface, h, m.smoothstep(1.5, 15, d(g, .green, at)));
    }
    h = m.lerp(tee_y, h, m.smoothstep(0.6, 7, d(g, .tee, at)));
    const sand = d(g, .bunker, at);
    h += 0.22 * m.smoothstep(2.6, 0.7, sand) * m.smoothstep(0.5, 3, d(g, .green, at)) - 1.15 * m.smoothstep(0.5, -2.6, sand);
    if (l.water.len > 0) {
        const wet = d(g, .water, at);
        const shore = l.water_y + bank;
        // The bank steepens to finish before it reaches a green.
        const run = m.clamp(wet + d(g, .green, at), 2.5, 13);
        h = m.lerp(shore, @max(h, shore), m.smoothstep(0.5, run, wet));
        h -= 3.4 * m.smoothstep(0.9, -5, wet);
    }
    return h;
}

fn footing(o: Monument) f32 {
    var far: f32 = 0;
    for (Monument.solids(o.kind)) |s| far = @max(far, std.math.hypot(s.x, s.z) + s.radius);
    return far * o.size;
}

fn clearFor(g: *const Ground, x: f32, z: f32) bool {
    return g.edge(.fairway, x, z) > 5 and g.edge(.green, x, z) > 9 and g.edge(.water, x, z) > 3 and
        g.edge(.bunker, x, z) > 4 and g.edge(.tee, x, z) > 7 and g.edge(.path, x, z) > 2.5 and
        for (g.layout.buildings) |b| {
            const h = Building.half(b.kind);
            if (@abs(x - b.x) < h[0] + 3.5 and @abs(z - b.z) < h[1] + 3.5) break false;
        } else for (g.layout.monuments) |o| {
            if (std.math.hypot(x - o.x, z - o.z) < Tree.form(.oak).crown_r + 2 + footing(o)) break false;
        } else true;
}

fn plant(alloc: std.mem.Allocator, g: *const Ground) ![]Tree {
    if (g.layout.indoor) return &.{};
    var list = std.ArrayList(Tree).init(alloc);
    errdefer list.deinit();
    var rng = m.Rng.init(g.layout.seed);
    if (g.layout.lone_tree) |at| try list.append(.{ .base = g.seat(at[0], at[1]), .size = 1.25 * g.layout.tree_size, .kind = .oak, .turn = 0.6, .lone = true });
    for (g.layout.groves) |grove| {
        const lo, const hi = boundsOf(grove.blob);
        try scatter(&list, g, &rng, lo, hi, grove.spacing, grove);
    }
    const w: f32 = @floatFromInt(g.w);
    const d: f32 = @floatFromInt(g.d);
    try scatter(&list, g, &rng, .{ g.x0 + 4, g.z0 + 4 }, .{ g.x0 + w - 4, g.z0 + d - 4 }, 10.5 * @max(0.62, g.layout.tree_size), null);
    return list.toOwnedSlice();
}

const lone_room = 17;
fn scatter(list: *std.ArrayList(Tree), g: *const Ground, rng: *m.Rng, lo: [2]f32, hi: [2]f32, step: f32, grove: ?Grove) !void {
    var z = lo[1];
    while (z <= hi[1]) : (z += step) {
        var x = lo[0];
        while (x <= hi[0]) : (x += step) {
            const px = x + rng.signed() * step * 0.42;
            const pz = z + rng.signed() * step * 0.42;
            const size = rng.range(0.78, 1.28) * g.layout.tree_size;
            const turn = rng.range(0, std.math.tau);
            const pick = rng.unit();
            const inside = if (grove) |gr| chain(gr.blob, px, pz) < 0 else g.edge(.bounds, px, pz) > 4;
            if (!inside or !clearFor(g, px, pz)) continue;
            if (g.layout.lone_tree) |at| if (std.math.hypot(px - at[0], pz - at[1]) < lone_room) continue;
            const kind = if (grove) |gr| gr.kind else border(m.noise(px / 70, pz / 70, g.layout.seed + 20), pick);
            try list.append(.{ .base = g.seat(px, pz), .size = size, .kind = kind, .turn = turn });
        }
    }
}

fn border(n: f32, pick: f32) TreeKind {
    if (pick < 0.12) return .birch;
    return if (n + (pick - 0.5) * 0.5 > 0) .oak else .pine;
}
