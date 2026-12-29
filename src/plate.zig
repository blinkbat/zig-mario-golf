const std = @import("std");
const m = @import("mathx.zig");

/// One short list of inks per place. See docs/ART.md.
pub const Plate = struct {
    ink: u24,
    paper: u24,
    /// What shade does to a color: it is multiplied by this.
    shade: u24,
    sky_high: u24,
    sky_low: u24,
    orb: u24,
    fairway: u24,
    green: u24,
    rough: u24,
    deep: u24,
    sand: u24,
    water: u24,
    path: u24,
    bark: u24,
    stone: u24,
    lamp: u24,
    /// Oak, pine and birch crowns, two inks each.
    leaves: [3][2]u24,
    /// Degrees: right of straight down the hole, then up.
    orb_at: [2]f32,
    orb_size: f32,
    /// Where the light falls from. It may cheat away from the orb.
    light_at: [2]f32,
    lamps: f32 = 0,
    mist: f32 = 0.5,
    ridge_height: f32 = 1,
    cloud_cover: f32 = 0.5,
    cloud_shear: f32 = 0,

    pub const pigments = [_][]const u8{
        "ink",   "paper", "shade", "sky_high", "sky_low", "orb",  "fairway", "green",
        "rough", "deep",  "sand",  "water",    "path",    "bark", "stone",   "lamp",
    };
    pub fn inks(p: *const Plate) [pigments.len][3]f32 {
        var out: [pigments.len][3]f32 = undefined;
        inline for (pigments, 0..) |name, i| out[i] = rgb(@field(p, name));
        return out;
    }
    pub fn light(p: *const Plate) m.Vec3 {
        return toward(p.light_at);
    }
    pub fn orbDir(p: *const Plate) m.Vec3 {
        return toward(p.orb_at);
    }
};

/// Outliers: two inks that belong to no plate. Each means one thing, so neither may decorate. See docs/ART.md.
pub const beckon = 0xf53a86;
pub const bliss = 0x36f0dc;

fn toward(at: [2]f32) m.Vec3 {
    const up = m.radians(at[1]);
    return m.add(m.scale(m.heading(m.radians(at[0])), @cos(up)), m.v3(0, @sin(up), 0));
}
fn rgb(c: u24) [3]f32 {
    return .{ @as(f32, @floatFromInt(c >> 16)) / 255, @as(f32, @floatFromInt((c >> 8) & 255)) / 255, @as(f32, @floatFromInt(c & 255)) / 255 };
}

pub const rose = Plate{
    .ink = 0x2a1a2c,
    .paper = 0xe2d3ae,
    .shade = 0x897fae,
    .sky_high = 0x633956,
    .sky_low = 0xf3a363,
    .orb = 0xf7c780,
    .fairway = 0x7f9468,
    .green = 0xa7b27c,
    .rough = 0x496e5e,
    .deep = 0x244d4b,
    .sand = 0xcdb084,
    .water = 0x3a4a5c,
    .path = 0xa67552,
    .bark = 0x4a2c3c,
    .stone = 0x9c8c88,
    .lamp = 0xf0a24a,
    .leaves = .{ .{ 0xbc5028, 0x792840 }, .{ 0x244d4b, 0x443953 }, .{ 0xd48c35, 0xbc5028 } },
    .orb_at = .{ -32, 9 },
    .orb_size = 4.7,
    .light_at = .{ -112, 34 },
    .lamps = 1,
    .mist = 0.4,
    .ridge_height = 0.93,
    .cloud_shear = 0.031,
};

pub const mustard = Plate{
    .ink = 0x2c1a2a,
    .paper = 0xe6d7ae,
    .shade = 0x877ba7,
    .sky_high = 0xb35832,
    .sky_low = 0xf1ba61,
    .orb = 0xf7dc94,
    .fairway = 0x96a159,
    .green = 0xb6c681,
    .rough = 0x3c7060,
    .deep = 0x224f50,
    .sand = 0xd8bc88,
    .water = 0x2c4c58,
    .path = 0x8f6a4e,
    .bark = 0x4b2a38,
    .stone = 0xa79a82,
    .lamp = 0xf0a24a,
    .leaves = .{ .{ 0xbe4824, 0x7c2539 }, .{ 0x23534e, 0x535f39 }, .{ 0xe69725, 0xba5420 } },
    .orb_at = .{ 13.0, 8.0 },
    .orb_size = 4.9,
    .light_at = .{ -78, 31 },
    .mist = 0.35,
    .ridge_height = 0.83,
    .cloud_cover = 0.33,
    .cloud_shear = -0.017,
};

pub const fog = Plate{
    .ink = 0x251e33,
    .paper = 0xe2d3b8,
    .shade = 0x9384af,
    .sky_high = 0x68536e,
    .sky_low = 0xc7bcb0,
    .orb = 0xf3deb0,
    .fairway = 0x89a789,
    .green = 0xbfc78e,
    .rough = 0x526e68,
    .deep = 0x343e51,
    .sand = 0xd5b790,
    .water = 0x504660,
    .path = 0x926659,
    .bark = 0x42293e,
    .stone = 0xa69485,
    .lamp = 0xefad51,
    .leaves = .{ .{ 0xb84f35, 0x80404b }, .{ 0x293a46, 0x414355 }, .{ 0xd58c4a, 0x8c4c42 } },
    .orb_at = .{ -14, 9 },
    .orb_size = 6.2,
    .light_at = .{ 65, 26 },
    .mist = 0.61,
    .ridge_height = 0.66,
    .cloud_cover = 0.86,
    .cloud_shear = 0.005,
};

pub const ember = Plate{
    .ink = 0x2c172b,
    .paper = 0xe8d2a7,
    .shade = 0x926d9f,
    .sky_high = 0x542441,
    .sky_low = 0xf17746,
    .orb = 0xffcc78,
    .fairway = 0xa99a60,
    .green = 0xcebf85,
    .rough = 0x706048,
    .deep = 0x513949,
    .sand = 0xe5ae76,
    .water = 0x513549,
    .path = 0x975247,
    .bark = 0x421d32,
    .stone = 0xbf805d,
    .lamp = 0xf6b65a,
    .leaves = .{ .{ 0xc8401e, 0x792634 }, .{ 0x362b42, 0x512f42 }, .{ 0xe88127, 0xba3f24 } },
    .orb_at = .{ 11, 6 },
    .orb_size = 5.4,
    .light_at = .{ -62, 25 },
    .mist = 0.32,
    .ridge_height = 1.28,
    .cloud_cover = 0.44,
    .cloud_shear = 0.082,
};

pub const all = [_]Plate{ rose, mustard, fog, ember };

fn value(c: u24) f32 {
    const v = rgb(c);
    return 0.30 * v[0] + 0.59 * v[1] + 0.11 * v[2];
}

/// How a color sits once its lightness is taken out.
fn chroma(c: u24) [2]f32 {
    const v = rgb(c);
    return .{ v[0] - v[1], (v[0] + v[1]) / 2 - v[2] };
}

test "outliers stand clear of every ink and of each other" {
    const apart = struct {
        fn far(a: u24, b: u24) bool {
            const p = chroma(a);
            const q = chroma(b);
            return std.math.hypot(p[0] - q[0], p[1] - q[1]) > 0.35;
        }
    }.far;
    try std.testing.expect(apart(beckon, bliss));
    for (all) |p| {
        inline for (std.meta.fields(Plate)) |f| if (f.type == u24)
            for ([_]u24{ beckon, bliss }) |o| try std.testing.expect(apart(o, @field(p, f.name)));
        for (p.leaves) |pair| for (pair) |c| for ([_]u24{ beckon, bliss }) |o| try std.testing.expect(apart(o, c));
    }
}

test "every plate reads in gray: green, fairway, rough, deep, ink" {
    for (all) |p| {
        const steps = [_]f32{ value(p.paper), value(p.green), value(p.fairway), value(p.rough), value(p.deep), value(p.ink) };
        for (steps[0 .. steps.len - 1], steps[1..]) |a, b| try std.testing.expect(a - b > 0.045);
        try std.testing.expect(value(p.ink) < 0.16 and p.ink != 0);
        try std.testing.expect(value(p.paper) < 0.88);
        for (p.leaves) |pair| for (pair) |c| try std.testing.expect(value(p.fairway) - value(c) > -0.16);
    }
}
