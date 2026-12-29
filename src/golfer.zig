const std = @import("std");
const m = @import("mathx.zig");

pub const Stat = enum {
    drive,
    height,
    impact,
    control,
    spin,

    pub fn label(s: Stat) [:0]const u8 {
        return switch (s) {
            .drive => "Drive",
            .height => "Height",
            .impact => "Impact",
            .control => "Control",
            .spin => "Spin",
        };
    }
    pub fn about(s: Stat) [:0]const u8 {
        return switch (s) {
            .drive => "How far you hit every club",
            .height => "Higher flight, softer landing, more wind",
            .impact => "A wider sweet spot on the meter",
            .control => "Mistakes stray less",
            .spin => "The ball bites and curves harder",
        };
    }
};
pub const Stats = std.EnumArray(Stat, f32);

pub fn driveYards(stat: f32) f32 {
    return 200 + 3 * stat;
}
/// What every other skill loses when one is trained. Length costs precision twice over.
const rust = 0.2;

pub const Golfer = struct {
    level: u16 = 1,
    xp: u32 = 0,
    points: u16 = 0,
    stats: Stats = Stats.init(.{ .drive = 0, .height = 0, .impact = 1, .control = 1, .spin = 0 }),

    pub fn driver(g: *const Golfer) f32 {
        return driveYards(g.stats.get(.drive));
    }
    pub fn goal(g: *const Golfer) u32 {
        return goalAt(g.level);
    }
    /// How far along the current level is, from 0 to 1.
    pub fn climb(g: *const Golfer) f32 {
        return @as(f32, @floatFromInt(g.xp)) / @as(f32, @floatFromInt(g.goal()));
    }
    pub fn earn(g: *Golfer, amount: u32) void {
        g.xp +|= amount;
        while (g.xp >= g.goal()) {
            if (g.level == std.math.maxInt(u16)) {
                g.xp = g.goal() - 1;
                break;
            }
            g.xp -= g.goal();
            g.gainLevel();
        }
    }
    pub fn gainLevel(g: *Golfer) void {
        if (g.level == std.math.maxInt(u16)) return;
        g.level += 1;
        g.points += 1;
    }
    /// The stats as they would stand after putting a point into `stat`.
    pub fn trained(g: *const Golfer, stat: Stat) Stats {
        var out = g.stats;
        for (std.enums.values(Stat)) |s| {
            if (s == stat) {
                out.set(s, out.get(s) + 1);
            } else if (s != .drive) {
                const precise = s == .impact or s == .control;
                out.set(s, @max(floor, out.get(s) - rust * @as(f32, if (stat == .drive and precise) 2 else 1)));
            }
        }
        return out;
    }
    pub fn train(g: *Golfer, stat: Stat) void {
        if (g.points == 0) return;
        g.stats = g.trained(stat);
        g.points -= 1;
    }
};
pub const floor: f32 = -5;

fn goalAt(level: u16) u32 {
    return 30 + 15 * @as(u32, level);
}

pub const practice_xp: u32 = 6;
const Result = struct { name: [:0]const u8, xp: u32 };
pub fn result(strokes: u32, par: u32) Result {
    if (strokes == 1) return .{ .name = "Hole in One!", .xp = 150 };
    return switch (@as(i32, @intCast(strokes)) - @as(i32, @intCast(par))) {
        std.math.minInt(i32)...-3 => .{ .name = "Albatross!", .xp = 120 },
        -2 => .{ .name = "Eagle!", .xp = 70 },
        -1 => .{ .name = "Birdie!", .xp = 40 },
        0 => .{ .name = "Par", .xp = 25 },
        1 => .{ .name = "Bogey", .xp = 12 },
        2 => .{ .name = "Double Bogey", .xp = 6 },
        3 => .{ .name = "Triple Bogey", .xp = 2 },
        else => .{ .name = "Hole Out", .xp = 2 },
    };
}

test "training one skill raises it and costs the others, but never the drive" {
    var g = Golfer{};
    for (std.enums.values(Stat)) |s| {
        const after = g.trained(s);
        try std.testing.expect(after.get(s) > g.stats.get(s));
        for (std.enums.values(Stat)) |o| {
            if (o == s) continue;
            if (o == .drive) try std.testing.expectEqual(g.stats.get(o), after.get(o)) else try std.testing.expect(after.get(o) < g.stats.get(o));
        }
    }
}

test "experience carries over a level and grants one point per level" {
    var g = Golfer{};
    const first = g.goal();
    g.earn(first + 5);
    try std.testing.expectEqual(@as(u16, 2), g.level);
    try std.testing.expectEqual(@as(u32, 5), g.xp);
    try std.testing.expectEqual(@as(u16, 1), g.points);
}

test "a better score never earns less" {
    for (3..6) |par| for (1..9) |s| try std.testing.expect(result(@intCast(s), @intCast(par)).xp >= result(@intCast(s + 1), @intCast(par)).xp);
}
