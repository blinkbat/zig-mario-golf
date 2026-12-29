const std = @import("std");
const m = @import("mathx.zig");
const ball = @import("ball.zig");
const swing = @import("swing.zig");
const golfer = @import("golfer.zig");
const ground = @import("ground.zig");
const Play = @import("play.zig").Play;
const courses = @import("courses.zig");
const expect = std.testing.expect;

/// Flat fairway for measuring carry and roll.
const range = ground.Layout{
    .name = "Range",
    .tee = .{ 0, 0 },
    .pin = .{ 45, -150 },
    .bounds = &.{ .{ .x = 0, .z = 0, .r = 40 }, .{ .x = 0, .z = -260, .r = 60 } },
    .fairway = &.{&.{ .{ .x = 0, .z = 0, .r = 50 }, .{ .x = 0, .z = -270, .r = 50 } }},
    .green = &.{},
    .roll = 0,
    .seed = 1,
};
const lawn = blk: {
    var l = range;
    l.green = &.{&.{ .{ .x = 0, .z = -40, .r = 40 }, .{ .x = 0, .z = -230, .r = 40 } }};
    break :blk l;
};

const Flight = struct { carry: f32, total: f32, side: f32, apex: f32, time: f32 };
fn fly(g: *const ground.Ground, shot: swing.Shot, who: *const golfer.Golfer, wind: m.Vec3) Flight {
    var b = ball.Ball{ .pos = g.seat(0, -45) };
    const from = b.pos;
    b.strike(swing.launch(shot, who));
    var out = Flight{ .carry = 0, .total = 0, .side = 0, .apex = 0, .time = 0 };
    while (b.fate == .moving) {
        _ = b.advance(g, wind);
        out.apex = @max(out.apex, b.pos.y - from.y);
        if (b.airborne and b.first_landing == null) out.time += ball.step;
    }
    if (b.first_landing) |l| out.carry = from.z - l.z;
    out.total = from.z - b.pos.z;
    out.side = b.pos.x;
    return out;
}
fn full(club: swing.Club) swing.Shot {
    return .{ .club = club, .mode = .normal, .yaw = 0, .power = 1, .half = 0.05 };
}
fn report(name: []const u8, f: Flight) void {
    if (std.process.hasEnvVarConstant("FEEL")) std.debug.print("{s:<22} carry {d:>5.1}  total {d:>5.1}  side {d:>6.1}  apex {d:>4.1}  air {d:.1}s\n", .{ name, f.carry, f.total, f.side, f.apex, f.time });
}

test "long clubs run, short clubs stop, and the driver stays in the air long enough to watch" {
    var g = try ground.Ground.init(std.testing.allocator, &range);
    defer g.deinit();
    const who = golfer.Golfer{};
    var last: f32 = 1e9;
    var c: swing.Club = .w1;
    while (c != .putter) : (c = @enumFromInt(@intFromEnum(c) + 1)) {
        const f = fly(&g, full(c), &who, m.zero3);
        report(@tagName(c), f);
        try expect(f.total < last);
        last = f.total;
        try expect(f.total >= f.carry - 1);
    }
    const drive = fly(&g, full(.w1), &who, m.zero3);
    const wedge = fly(&g, full(.pw), &who, m.zero3);
    try expect(drive.total - drive.carry > 8 and drive.total - drive.carry < 32);
    try expect(wedge.total - wedge.carry < 8);
    try expect(drive.time > 3 and drive.time < 7);
}

test "the wind matters, and matters more to a high ball" {
    var g = try ground.Ground.init(std.testing.allocator, &range);
    defer g.deinit();
    const who = golfer.Golfer{};
    const still = fly(&g, full(.i7), &who, m.zero3);
    const into = fly(&g, full(.i7), &who, m.v3(0, 0, 10));
    const with = fly(&g, full(.i7), &who, m.v3(0, 0, -10));
    const across = fly(&g, full(.i7), &who, m.v3(10, 0, 0));
    var low = full(.i7);
    low.contact = .{ 0, 1 };
    const low_across = fly(&g, low, &who, m.v3(10, 0, 0));
    report("7I into 10mph", into);
    report("7I with 10mph", with);
    report("7I across 10mph", across);
    report("7I low across", low_across);
    try expect(into.carry < still.carry - 3 and with.carry > still.carry + 3);
    try expect(across.side > 3 and across.side < 25);
    try expect(low_across.side < across.side);
}

test "contact shapes the shot: struck left it bends right, struck high it flies low" {
    var g = try ground.Ground.init(std.testing.allocator, &range);
    defer g.deinit();
    const who = golfer.Golfer{};
    var bent = full(.w1);
    bent.contact = .{ -1, 0 };
    const fade = fly(&g, bent, &who, m.zero3);
    bent.contact = .{ 0, 1 };
    const low = fly(&g, bent, &who, m.zero3);
    var sliced = full(.w1);
    sliced.miss = -0.08;
    const slice = fly(&g, sliced, &who, m.zero3);
    sliced.miss = -0.04;
    const pushed = fly(&g, sliced, &who, m.zero3);
    report("1W full fade", fade);
    report("1W struck high", low);
    report("1W slice", slice);
    report("1W just late", pushed);
    try expect(fade.side > 8 and fade.side < 45);
    try expect(low.apex < fly(&g, full(.w1), &who, m.zero3).apex * 0.7);
    try expect(slice.side > pushed.side and pushed.side > 0);
}

test "spin bites on a green: super backspin pulls back past where it lands, topspin runs on" {
    var g = try ground.Ground.init(std.testing.allocator, &lawn);
    defer g.deinit();
    const who = golfer.Golfer{};
    var run: [5]f32 = undefined;
    for ([_]swing.Spin{ .super_back, .back, .none, .top, .super_top }, 0..) |spin, i| {
        var s = full(.i9);
        s.spin = spin;
        const f = fly(&g, s, &who, m.zero3);
        report(@tagName(spin), f);
        run[i] = f.total - f.carry;
        if (i > 0) try expect(run[i] > run[i - 1]);
    }
    try expect(run[0] < 0 and run[4] > run[2] + 3);
}

test "a putt on the level rolls the distance on the meter" {
    var g = try ground.Ground.init(std.testing.allocator, &lawn);
    defer g.deinit();
    const who = golfer.Golfer{};
    for ([_]swing.Mode{ .putt_short, .putt_mid, .putt_long }) |mode| for ([_]f32{ 0.5, 1 }) |power| {
        const f = fly(&g, .{ .club = .putter, .mode = mode, .yaw = 0, .power = power, .half = 0.08 }, &who, m.zero3);
        const want = swing.reach(.putter, mode, &who) * power;
        report(@tagName(mode), f);
        try expect(@abs(f.total - want) < 0.10 * want + 0.3);
    };
}

fn settle(p: *Play) !void {
    for (0..60 * 60) |_| {
        p.update(1.0 / 60.0, .{});
        if (p.phase == .aim or p.phase == .over) return;
    }
    return error.NeverSettled;
}
fn begin(g: *const ground.Ground, who: *golfer.Golfer, powers: *u8) Play {
    var p = Play.init(g, who, .greenhorn, powers, 3);
    p.phase = .aim;
    p.wind = m.zero3;
    return p;
}
fn strikeAt(p: *Play, target: m.Vec3, speed: f32) void {
    p.shot = .{ .club = .putter, .mode = .putt_mid, .yaw = p.yaw, .power = 1, .half = 1 };
    p.from = p.ball.pos;
    p.strokes += 1;
    p.ball.strike(.{ .vel = m.scale(m.norm(m.flat(m.sub(target, p.ball.pos))), speed), .lift = 0 });
    p.phase = .flight;
}

test "fast shots hit the near face of a pail and cannot skip the flagstick" {
    var g = try ground.Ground.init(std.testing.allocator, &courses.hole);
    defer g.deinit();
    for (g.layout.monuments) |o| {
        if (o.kind != .pail) continue;
        const base = g.seat(o.x, o.z);
        var b = ball.Ball{ .pos = m.add(base, m.v3(0, 0.35, 0.45)) };
        b.strike(.{ .vel = m.v3(0, 5, -62), .lift = 0 });
        try std.testing.expectEqual(ball.Event.trunk, b.advance(&g, m.zero3));
        try expect(b.pos.z > base.z and b.vel.z > 0);
        try expect(b.advance(&g, m.zero3) != .trunk);
    }
    var b = ball.Ball{ .pos = m.add(g.pin(), m.v3(0, 1, 0.25)) };
    b.strike(.{ .vel = m.v3(0, 1, -62), .lift = 0 });
    try std.testing.expectEqual(ball.Event.flag, b.advance(&g, m.zero3));
    try expect(b.advance(&g, m.zero3) != .flag);
    for ([_]f32{ 0.03, 0.3 }, [_]bool{ true, false }) |above, hits| {
        b.pos = m.add(g.pin(), m.v3(0, ball.flag_height + above, 0.25));
        b.strike(.{ .vel = m.v3(0, 1, -62), .lift = 0 });
        b.vel.y = -20;
        try std.testing.expectEqual(hits, b.advance(&g, m.zero3) == .flag);
    }
}

test "a dry bank above the waterline is playable and a splash lands at the surface" {
    var g = try ground.Ground.init(std.testing.allocator, &courses.hole);
    defer g.deinit();
    for ([_][2]f32{ .{ -13, -260 }, .{ -12, -290 } }, 0..) |at, i| {
        const bed = g.seat(at[0], at[1]);
        const wet = i == 1;
        try expect(g.edge(.water, bed.x, bed.z) < 0);
        try expect((bed.y < g.layout.water_y) == wet);
        var b = ball.Ball{ .pos = m.add(bed, m.up3), .vel = m.v3(0, -5, 0), .airborne = true, .fate = .moving };
        for (0..120) |_| {
            _ = b.advance(&g, m.zero3);
            if (b.first_landing != null) break;
        }
        try expect((b.fate == .water) == wet);
        try std.testing.expectEqual(@max(bed.y, g.layout.water_y), b.first_landing.?.y);
        if (!wet) try std.testing.expectEqualDeep(bed, b.dry);
    }
}

test "water costs a stroke and drops you dry; out of bounds costs one and sends you back" {
    var g = try ground.Ground.init(std.testing.allocator, &courses.hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = @import("play.zig").powers_per_round;
    var p = begin(&g, &who, &powers);
    p.ball.pos = g.seat(-12, -238);
    strikeAt(&p, g.seat(-12, -290), 60);
    try settle(&p);
    try std.testing.expectEqual(@as(u32, 2), p.strokes);
    try expect(g.edge(.water, p.ball.pos.x, p.ball.pos.z) > 0);
    try expect(p.ball.pos.z > -275);

    p.ball.pos = g.tee();
    p.strokes = 0;
    strikeAt(&p, m.v3(-300, 0, 60), 150);
    try settle(&p);
    try std.testing.expectEqual(@as(u32, 2), p.strokes);
    try expect(m.distXZ(p.ball.pos, g.tee()) < 0.1);
}

test "a dying putt drops, a hammered one lips past" {
    var g = try ground.Ground.init(std.testing.allocator, &courses.hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = @import("play.zig").powers_per_round;
    for ([_]struct { f32, bool }{ .{ 1.9, true }, .{ 9, false } }) |case| {
        var p = begin(&g, &who, &powers);
        p.ball.pos = g.seat(g.pin().x, g.pin().z + 1);
        strikeAt(&p, g.pin(), case[0]);
        try settle(&p);
        try std.testing.expectEqual(case[1], p.phase == .over);
        if (case[1]) try expect(p.greens_hit);
    }
}

test "only full power with pure impact saves a power shot" {
    var g = try ground.Ground.init(std.testing.allocator, &courses.hole);
    defer g.deinit();
    for ([_]struct { power: f32, miss: f32, free: bool }{
        .{ .power = 1, .miss = 0, .free = true },
        .{ .power = 1, .miss = 0.05, .free = false },
        .{ .power = 0.75, .miss = 0, .free = false },
    }) |case| {
        var who = golfer.Golfer{};
        var powers: u8 = 1;
        var p = begin(&g, &who, &powers);
        p.mode = .power;
        p.meter = .{ .stage = .closing, .power = case.power, .miss = case.miss, .window = 0.01 };
        p.phase = .meter;
        p.update(1.0 / 60.0, .{});
        try std.testing.expectEqual(@as(u8, @intFromBool(case.free)), powers);
    }
}
