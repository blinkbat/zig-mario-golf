const std = @import("std");
const m = @import("mathx.zig");
const ball = @import("ball.zig");
const ground = @import("ground.zig");
const golfer = @import("golfer.zig");

pub const Club = enum {
    w1,
    w3,
    w5,
    i3,
    i5,
    i6,
    i7,
    i8,
    i9,
    pw,
    sw,
    putter,

    pub const Kind = enum { wood, iron, putter };
    pub fn kind(c: Club) Kind {
        return switch (c) {
            .w1, .w3, .w5 => .wood,
            .i3, .i5, .i6, .i7, .i8, .i9, .pw, .sw => .iron,
            .putter => .putter,
        };
    }

    const Spec = struct { name: [:0]const u8, share: f32, loft: f32, lift: f32, meet: f32 };
    pub fn spec(c: Club) Spec {
        return switch (c) {
            .w1 => .{ .name = "1W", .share = 1.00, .loft = 13, .lift = 0.62, .meet = 0.86 },
            .w3 => .{ .name = "3W", .share = 0.92, .loft = 15, .lift = 0.62, .meet = 0.90 },
            .w5 => .{ .name = "5W", .share = 0.85, .loft = 18, .lift = 0.60, .meet = 0.94 },
            .i3 => .{ .name = "3I", .share = 0.78, .loft = 19, .lift = 0.56, .meet = 0.90 },
            .i5 => .{ .name = "5I", .share = 0.70, .loft = 23, .lift = 0.54, .meet = 0.95 },
            .i6 => .{ .name = "6I", .share = 0.645, .loft = 26, .lift = 0.52, .meet = 1.00 },
            .i7 => .{ .name = "7I", .share = 0.59, .loft = 30, .lift = 0.50, .meet = 1.05 },
            .i8 => .{ .name = "8I", .share = 0.53, .loft = 34, .lift = 0.48, .meet = 1.10 },
            .i9 => .{ .name = "9I", .share = 0.47, .loft = 39, .lift = 0.46, .meet = 1.15 },
            .pw => .{ .name = "PW", .share = 0.40, .loft = 45, .lift = 0.42, .meet = 1.20 },
            .sw => .{ .name = "SW", .share = 0.31, .loft = 54, .lift = 0.36, .meet = 1.20 },
            .putter => .{ .name = "PT", .share = 0, .loft = 0, .lift = 0, .meet = 1.6 },
        };
    }
    pub fn carry(c: Club, g: *const golfer.Golfer) f32 {
        return c.spec().share * g.driver();
    }
    pub fn next(c: Club, by: i32) Club {
        const top = @intFromEnum(Club.sw);
        return @enumFromInt(std.math.clamp(@as(i32, @intFromEnum(c)) + by, 0, top));
    }
};

pub const Mode = enum {
    normal,
    power,
    short,
    chip,
    putt_short,
    putt_mid,
    putt_long,

    pub fn label(s: Mode) [:0]const u8 {
        return switch (s) {
            .normal => "Normal",
            .power => "Power",
            inline .short, .chip => |mode| std.fmt.comptimePrint("{d}y", .{comptime mode.fixed().?}),
            .putt_short => "Short",
            .putt_mid => "Middle",
            .putt_long => "Long",
        };
    }
    pub fn pace(s: Mode) f32 {
        return if (s == .power) 1.16 else if (s.isPutt()) 0.92 else 1;
    }
    pub fn isPutt(s: Mode) bool {
        return switch (s) {
            .putt_short, .putt_mid, .putt_long => true,
            else => false,
        };
    }
    fn fixed(s: Mode) ?f32 {
        return switch (s) {
            .normal, .power => null,
            .short => 60,
            .chip => 30,
            .putt_short => 11,
            .putt_mid => 33,
            .putt_long => 66,
        };
    }
    /// The next mode the player may cycle to with this club in hand.
    pub fn cycled(s: Mode, club: Club, powers: u8) Mode {
        return switch (s) {
            .putt_short => .putt_mid,
            .putt_mid => .putt_long,
            .putt_long => .putt_short,
            .normal => if (club == .pw or club == .sw) .short else if (powers > 0) .power else .normal,
            .short => .chip,
            .power, .chip => .normal,
        };
    }
};

const power_gain = 1.12;
/// Yards a full meter is worth.
pub fn reach(club: Club, mode: Mode, g: *const golfer.Golfer) f32 {
    return mode.fixed() orelse club.carry(g) * @as(f32, if (mode == .power) power_gain else 1);
}

pub const Spin = enum {
    none,
    top,
    back,
    super_top,
    super_back,

    pub fn label(s: Spin) [:0]const u8 {
        return switch (s) {
            .none => "",
            .top => "Topspin",
            .back => "Backspin",
            .super_top => "Super Topspin",
            .super_back => "Super Backspin",
        };
    }
    fn amount(s: Spin) f32 {
        return switch (s) {
            .none => 0.45,
            .top => -0.25,
            .back => 1.1,
            .super_top => -0.8,
            .super_back => 2.0,
        };
    }
    /// Read off the two presses that close a swing.
    pub fn of(first: Press, second: ?Press) Spin {
        const s = second orelse return .none;
        return switch (first) {
            .a => if (s == .a) .top else .super_top,
            .b => if (s == .b) .back else .super_back,
        };
    }
};
pub const Press = enum { a, b };

/// Half-width of the forgiving strip around the impact mark, in meter lengths.
const meet_base = 0.052;
pub const perfect = 0.0173;
/// A power press this close to the end counts as full.
const full_snap = 0.018;

pub fn meetHalf(club: Club, mode: Mode, lie: ground.Surface, g: *const golfer.Golfer) f32 {
    const stat = 1 + 0.07 * g.stats.get(.impact);
    const strain: f32 = if (mode == .power) 0.66 else 1;
    return @max(perfect * 1.25, meet_base * stat * strain * club.spec().meet * lie.feel().meet);
}

pub const Meter = struct {
    /// 0 on the impact mark, 1 at full power, negative past the mark.
    at: f32 = 0,
    stage: Stage = .idle,
    power: f32 = 0,
    /// Positive when the press came early.
    miss: f32 = 0,
    first: Press = .a,
    second: ?Press = null,
    window: f32 = 0,
    whiffed: bool = false,

    pub const Stage = enum { idle, rising, falling_unset, falling, closing, done };
    pub const overrun = 0.13;
    const sweep = 1.12;
    pub const spin_window = 0.22;

    pub fn start(s: *Meter) void {
        s.* = .{ .stage = .rising };
    }
    /// Returns true when the press landed on a stage that takes one.
    pub fn press(s: *Meter, p: Press) bool {
        switch (s.stage) {
            .rising, .falling_unset => {
                if (s.at < 0.05) return false;
                s.power = if (s.at > 1 - full_snap) 1 else s.at;
                s.stage = .falling;
            },
            .falling => {
                if (s.at > 0.3) return false;
                s.miss = s.at;
                s.first = p;
                s.window = spin_window;
                s.stage = .closing;
            },
            .closing => {
                if (s.second != null) return false;
                s.second = p;
            },
            .idle, .done => return false,
        }
        return true;
    }
    pub fn tick(s: *Meter, dt: f32, pace: f32) void {
        const move = dt * pace / sweep;
        switch (s.stage) {
            .rising => {
                s.at += move;
                if (s.at >= 1) {
                    s.at = 2 - s.at;
                    s.stage = .falling_unset;
                }
            },
            .falling_unset => {
                s.at -= move;
                if (s.at <= 0) s.* = .{};
            },
            .falling => {
                s.at -= move;
                if (s.at <= -overrun) {
                    s.whiffed = true;
                    s.miss = -overrun;
                    s.stage = .done;
                }
            },
            .closing => {
                s.window -= dt;
                if (s.window <= 0) s.stage = .done;
            },
            .idle, .done => {},
        }
    }
    pub fn spin(s: *const Meter) Spin {
        return if (s.whiffed) .none else Spin.of(s.first, s.second);
    }
};

pub const Shot = struct {
    club: Club,
    mode: Mode,
    yaw: f32,
    power: f32,
    miss: f32 = 0,
    half: f32,
    whiffed: bool = false,
    /// Where the club meets the ball, each in -1..1; +X is its right side, +Y its top.
    contact: [2]f32 = .{ 0, 0 },
    spin: Spin = .none,
    /// Share of full distance this lie gave up, already rolled.
    lie: f32 = 1,

    pub fn pure(s: Shot) bool {
        return s.power == 1 and !s.whiffed and @abs(s.miss) <= perfect;
    }
};

pub fn launch(s: Shot, g: *const golfer.Golfer) ball.Launch {
    const full = reach(s.club, s.mode, g);
    if (s.mode.isPutt()) {
        const push = if (@abs(s.miss) <= perfect) 0 else -s.miss / s.half * m.radians(2.2);
        const speed = ball.puttSpeed(full * s.power) * @as(f32, if (s.whiffed) 0.7 else 1);
        return .{ .vel = m.scale(m.heading(s.yaw + push), speed), .lift = 0 };
    }
    const control = 1 / (1 + 0.09 * @max(-4, g.stats.get(.control)));
    const spin_stat = 1 + 0.08 * @max(-5, g.stats.get(.spin));
    const spec = s.club.spec();
    const off = -s.miss / s.half;
    const inside = @abs(s.miss) <= s.half and !s.whiffed;
    var distance = full * s.power * s.lie;
    var side = -s.contact[0] * spin_stat;
    var push: f32 = 0;
    var loft = spec.loft + 0.6 * g.stats.get(.height) - 7 * s.contact[1];
    if (s.whiffed) {
        distance *= 0.22;
        loft = 5;
    } else if (!inside) {
        distance *= 0.72;
        side += std.math.sign(off) * 1.7 * control;
        push = std.math.sign(off) * m.radians(5) * control;
    } else if (@abs(s.miss) > perfect) {
        side += off * 0.42 * control;
        push = off * m.radians(1.6) * control;
        distance *= 1 - 0.05 * @abs(off);
    }
    var angle = m.radians(m.clamp(loft, 4, 64));
    const speed = while (true) {
        if (ball.speedFor(distance, angle, spec.lift)) |v| break v;
        if (angle <= ball.low_angle) break ball.max_speed;
        angle = @max(ball.low_angle, angle - m.radians(4));
    };
    const flat = m.scale(m.heading(s.yaw + push), speed * @cos(angle));
    return .{
        .vel = m.v3(flat.x, speed * @sin(angle), flat.z),
        .lift = spec.lift,
        .back = s.spin.amount() * spin_stat * (0.55 + spec.loft / 60),
        .side = side,
    };
}

/// The shortest club that still covers the distance.
pub fn suggest(yards: f32, lie: ground.Surface, g: *const golfer.Golfer) Club {
    const need = yards / @max(0.5, lie.feel().lie[1]);
    var c: Club = .sw;
    while (c != .w1 and c.carry(g) < need) c = c.next(-1);
    if (lie == .bunker or lie == .deep) return @enumFromInt(@max(@intFromEnum(c), @intFromEnum(Club.i5)));
    if (c == .w1 and lie != .tee) return .w3;
    return c;
}

const comfortable = 0.86;
pub fn suggestMode(club: Club, yards: f32) Mode {
    const modes: []const Mode = switch (club) {
        .putter => &.{ .putt_short, .putt_mid },
        .sw => &.{ .chip, .short },
        else => &.{},
    };
    for (modes) |mode| if (yards < comfortable * mode.fixed().?) return mode;
    return if (club == .putter) .putt_long else .normal;
}

test "a suggested mode always reaches, and a longer one is only suggested when it is needed" {
    const g = golfer.Golfer{};
    for ([_]Club{ .putter, .sw }) |club| {
        var last: f32 = 0;
        for (1..60) |yards| {
            const need: f32 = @floatFromInt(yards);
            const far = reach(club, suggestMode(club, need), &g);
            try std.testing.expect(far > need and far >= last);
            last = far;
        }
    }
}

test "the power press snaps to full only at the end and the meter returns to the mark" {
    var s = Meter{};
    s.start();
    while (s.stage == .rising) s.tick(1.0 / 60.0, 1);
    try std.testing.expect(s.press(.a));
    try std.testing.expectApproxEqAbs(@as(f32, 1), s.power, 0.02);
    while (s.at > 0.004) s.tick(1.0 / 60.0, 1);
    try std.testing.expect(s.press(.b));
    try std.testing.expect(!s.whiffed and @abs(s.miss) <= perfect);
    try std.testing.expect(s.press(.a));
    while (s.stage != .done) s.tick(1.0 / 60.0, 1);
    try std.testing.expectEqual(Spin.super_back, s.spin());
}

test "an unset swing puts itself away, a missed impact whiffs" {
    var s = Meter{};
    s.start();
    for (0..400) |_| s.tick(1.0 / 60.0, 1);
    try std.testing.expectEqual(Meter.Stage.idle, s.stage);
    s.start();
    for (0..30) |_| s.tick(1.0 / 60.0, 1);
    _ = s.press(.a);
    for (0..400) |_| s.tick(1.0 / 60.0, 1);
    try std.testing.expect(s.whiffed);
}

test "the perfect strip is at least two frames wide at 60 Hz" {
    for (std.enums.values(Mode)) |mode| try std.testing.expect(2 * perfect * Meter.sweep * 60 / mode.pace() >= 2);
}

test "a trained high shot still carries its advertised distance" {
    var g = golfer.Golfer{};
    g.stats.set(.height, 62);
    for ([_]Club{ .w5, .i7 }) |club| {
        const shot = Shot{ .club = club, .mode = .power, .yaw = 0, .power = 1, .half = 0.05, .contact = .{ 0, -1 } };
        const l = launch(shot, &g);
        const flown = ball.carry(m.len(l.vel), std.math.asin(l.vel.y / m.len(l.vel)), l.lift);
        try std.testing.expectApproxEqAbs(reach(club, shot.mode, &g), flown, 0.5);
    }
}

test "every club flies the yardage printed on it" {
    const g = golfer.Golfer{};
    var c: Club = .w1;
    while (c != .putter) : (c = @enumFromInt(@intFromEnum(c) + 1)) {
        const l = launch(.{ .club = c, .mode = .normal, .yaw = 0, .power = 1, .half = 0.05 }, &g);
        const flown = ball.carry(m.len(l.vel), std.math.asin(l.vel.y / m.len(l.vel)), l.lift);
        try std.testing.expectApproxEqAbs(c.carry(&g), flown, 0.5);
    }
}

test "early goes left, late goes right, and control shrinks both" {
    var wild = golfer.Golfer{};
    wild.stats.set(.control, 0);
    var calm = wild;
    calm.stats.set(.control, 10);
    const early = Shot{ .club = .w1, .mode = .normal, .yaw = 0, .power = 1, .half = 0.05, .miss = 0.04 };
    var late = early;
    late.miss = -0.04;
    try std.testing.expect(launch(early, &wild).vel.x < 0 and launch(early, &wild).side < 0);
    try std.testing.expect(launch(late, &wild).vel.x > 0 and launch(late, &wild).side > 0);
    try std.testing.expect(@abs(launch(late, &calm).side) < @abs(launch(late, &wild).side));
}
