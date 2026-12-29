const std = @import("std");
const plates = @import("plate.zig");
const rl = @import("raylib");
const m = @import("mathx.zig");
const gfx = @import("gfx.zig");
const ground = @import("ground.zig");
const golfer = @import("golfer.zig");
const figure = @import("figure.zig");
const swing = @import("swing.zig");
const audio = @import("audio.zig");
const ui = @import("ui.zig");
const ball = @import("ball.zig");
const talk = @import("talk.zig");
const banter = @import("banter.zig");
const Input = @import("input.zig").Input;
const glyph = @import("input.zig").glyph;
const hex = gfx.hex;
const v3 = m.v3;

fn stanceOn(g: *const ground.Ground, lie: m.Vec3, facing: m.Vec3) figure.Frame {
    var z = facing;
    var feet = m.mad(lie, z, -figure.stance);
    for (0..3) |_| {
        z = m.norm(m.sub(lie, g.seat(feet.x, feet.z)));
        feet = m.mad(lie, z, -figure.stance);
    }
    const x = m.norm(m.cross(z, g.normal(feet.x, feet.z)));
    return .{ .o = feet, .x = x, .y = m.cross(x, z), .z = z };
}

test "the stance follows uneven ground without moving the strike off the ball" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    for ([_][2]f32{ .{ 0, 0 }, .{ 22, -236 }, .{ 49, -329 }, .{ 30, -335 } }) |at| {
        const lie = g.seat(at[0], at[1]);
        for (0..12) |i| {
            const face = m.heading(m.radians(30 * @as(f32, @floatFromInt(i))));
            const f = stanceOn(&g, lie, face);
            try std.testing.expectApproxEqAbs(@as(f32, 1), m.len(f.y), 1e-5);
            try std.testing.expect(m.dot(f.y, m.up3) > 0);
            try std.testing.expectApproxEqAbs(g.heightAt(f.o.x, f.o.z), f.o.y, 0.001);
            try std.testing.expect(m.len(m.sub(m.mad(f.o, f.z, figure.stance), lie)) < 0.0001);
        }
    }
}

test "the golfer follows the next lie and holds the finish as the camera moves" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = powers_per_round;
    var p = Play.init(&g, &who, .greenhorn, &powers, 0);
    p.phase = .settle;
    p.ball.pos = g.seat(9, -204);
    const tee = p.actorFrame();
    p.resolve();
    const next = p.actorFrame();
    try std.testing.expectEqualDeep(p.ball.pos, p.from);
    try std.testing.expect(m.distXZ(tee.o, next.o) > figure.stance);
    try std.testing.expect(m.len(m.sub(m.mad(next.o, next.z, figure.stance), p.ball.pos)) < 0.0001);
    p.phase = .settle;
    p.ball.fate = .holed;
    p.clock = 2;
    const pose = p.actorFrame();
    p.cam.position = m.add(p.cam.position, v3(2, 0, 4));
    try std.testing.expectEqualDeep(pose, p.actorFrame());
    p.resolve();
    try std.testing.expectEqualDeep(pose, p.actorFrame());
    try std.testing.expectEqual(@as(f32, 2), p.clock);
}

test "fine shadows follow the ball until it is time to talk about it" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = powers_per_round;
    var p = Play.init(&g, &who, .greenhorn, &powers, 0);
    p.ball.pos = g.seat(9, -204);
    for ([_]Phase{ .flight, .settle }) |phase| {
        p.enter(phase);
        if (phase == .flight) p.clock = 2;
        p.moveCamera(0, .{});
        try std.testing.expectEqualDeep(p.ball.pos, p.castFocus());
    }
    p.phase = .chat;
    p.moveCamera(0, .{});
    try std.testing.expectEqualDeep(p.from, p.castFocus());
}

pub const powers_per_round = 6;
const fovy = 50;
const lens_near = 0.9;

/// A putt from inside this many yards that everyone expected to drop.
const gimme = 2.3;

pub const Phase = enum { flyover, chat, aim, meter, strike, flight, settle, over };

const Bit = struct {
    pos: m.Vec3,
    vel: m.Vec3,
    life: f32,
    size: f32,
    color: rl.Color,
    falls: f32 = 1,
    leaf: bool = false,
    divot: bool = false,

    fn radius(b: Bit, center: m.Vec3, ball_radius: f32) f32 {
        const s = b.size * m.smoothstep(0, 0.3, b.life);
        if (!b.divot) return s;
        const gap = m.len(m.sub(b.pos, center)) - ball_radius;
        return @min(s, @max(0, gap) / 1.4);
    }
};

test "divots can only spread into space the ball has cleared" {
    const bit = Bit{ .pos = m.zero3, .vel = m.zero3, .life = 1, .size = 0.08, .color = ui.ink, .divot = true };
    for ([_]f32{ figure.ball_radius, 0.13 }) |r| {
        for (0..30) |i| {
            const d = @as(f32, @floatFromInt(i)) * 0.01;
            const s = bit.radius(v3(d, 0, 0), r);
            try std.testing.expect(s >= 0 and s <= bit.size);
            try std.testing.expect(s * 1.4 <= @max(0, d - r) + 0.00001);
        }
        try std.testing.expectEqual(bit.size, bit.radius(m.up3, r));
    }
}

/// One hole in progress.
pub const Play = struct {
    g: *const ground.Ground,
    who: *golfer.Golfer,
    look: figure.Look,
    powers: *u8,
    wind: m.Vec3,
    rng: m.Rng,

    phase: Phase = .flyover,
    clock: f32 = 0,
    time: f32 = 0,
    ball: ball.Ball,
    from: m.Vec3,
    lie: ground.Surface = .tee,
    strokes: u32 = 0,
    practice_at: ?i32 = null,
    greens_hit: bool = false,

    yaw: f32 = 0,
    club: swing.Club = .w1,
    mode: swing.Mode = .normal,
    meter: swing.Meter = .{},
    contact: [2]f32 = .{ 0, 0 },
    backswing: f32 = 0,
    since_press: f32 = 0,
    shot: ?swing.Shot = null,
    pending_steps: f32 = 0,

    cam: rl.Camera3D = .{ .position = m.zero3, .target = m.zero3, .up = m.up3, .fovy = fovy, .projection = .perspective },
    trail: std.BoundedArray(m.Vec3, 160) = .{},
    trail_gap: f32 = 0,
    bits: std.BoundedArray(Bit, 256) = .{},
    call: [:0]const u8 = "",
    call_age: f32 = 9,
    note_buf: [48]u8 = undefined,
    note: [:0]const u8 = "",
    map: ?*const gfx.Stage = null,

    /// Set while Odette is keeping score.
    rapport: ?*banter.Rapport = null,
    talk: ?talk.Talk = null,
    odette: figure.Speech = .{},
    beside: m.Vec3 = m.zero3,
    stance: figure.Stance = .ready,
    had_words: bool = false,
    quiet: bool = false,
    asides: std.EnumArray(banter.Event, u8) = .initFill(0),
    restless: f32 = 0,

    const flyover_time = 5.2;
    const settle_time = 1.7;
    const cheer_time = 4.2;

    pub fn init(g: *const ground.Ground, who: *golfer.Golfer, look: figure.Look, powers: *u8, seed: u64) Play {
        var rng = m.Rng.init(seed);
        const blow = m.heading(rng.range(0, std.math.tau));
        const tee = g.tee();
        var p = Play{
            .g = g,
            .who = who,
            .look = look,
            .powers = powers,
            .wind = m.scale(blow, @round(g.layout.wind * rng.range(0.4, 1.3))),
            .rng = rng,
            .ball = .{ .pos = tee, .dry = tee },
            .from = tee,
        };
        p.address();
        p.moveCamera(0, .{});
        return p;
    }

    pub fn toPin(p: *const Play) f32 {
        return m.distXZ(p.ball.pos, p.g.pin());
    }
    fn aimDir(p: *const Play) m.Vec3 {
        return m.heading(p.yaw);
    }
    fn reach(p: *const Play) f32 {
        return swing.reach(p.club, p.mode, p.who);
    }
    pub fn putting(p: *const Play) bool {
        return p.mode.isPutt();
    }
    /// The spot a full, pure shot carries to in still air.
    pub fn target(p: *const Play) m.Vec3 {
        const far = if (p.putting()) @min(p.reach(), p.toPin()) else p.reach();
        const at = m.mad(p.ball.pos, p.aimDir(), far);
        return p.guideAt(at.x, at.z);
    }
    fn guideAt(p: *const Play, x: f32, z: f32) m.Vec3 {
        var at = p.g.seat(x, z);
        if (p.g.submerged(at.y)) at.y = p.g.layout.water_y;
        return at;
    }

    fn address(p: *Play) void {
        p.lie = p.g.surface(p.ball.pos.x, p.ball.pos.z);
        p.yaw = m.yawOf(m.sub(p.g.pin(), p.ball.pos));
        p.contact = .{ 0, 0 };
        p.meter = .{};
        p.backswing = 0;
        p.shot = null;
        p.trail.len = 0;
        const d = p.toPin();
        if (p.lie == .green) {
            p.club = .putter;
        } else {
            p.club = swing.suggest(d, p.lie, p.who);
        }
        p.mode = swing.suggestMode(p.club, d);
    }

    pub fn placeForShot(p: *Play) void {
        p.from = p.ball.pos;
        p.address();
        p.beside = p.sidelines();
    }

    pub fn join(p: *Play, rapport: *banter.Rapport) void {
        p.rapport = rapport;
        rapport.begin();
        p.beside = p.sidelines();
    }

    /// Where Odette stands for this lie: off the line, on dry turf, and nearer the better she knows you.
    fn sidelines(p: *const Play) m.Vec3 {
        const close = m.lerp(3.2, 2.2, if (p.rapport) |r| r.warmth() else 0);
        var at = p.ball.pos;
        for (0..12) |ring| for ([_]f32{ 1.12, 1.55, 0.92, 2.0, -1.45, -1.9, 2.6 }) |turn| {
            const q = m.mad(p.ball.pos, m.heading(p.yaw + turn), close + 0.7 * @as(f32, @floatFromInt(ring)));
            at = p.g.seat(q.x, q.z);
            if (p.roomFor(at)) return at;
        };
        return at;
    }
    fn clearOfSwing(p: *const Play, at: m.Vec3) bool {
        const dir = p.aimDir();
        const rel = m.norm(m.flat(m.sub(at, p.ball.pos)));
        if (@abs(m.dot(rel, dir)) > @cos(@as(f32, 0.5))) return false;
        const feet = m.mad(p.ball.pos, m.rightOf(dir), -figure.stance);
        return m.distXZ(at, feet) >= 1.5 and (p.putting() or m.distXZ(at, bagSpot(feet, dir)) >= 1);
    }
    pub fn bagSpot(feet: m.Vec3, dir: m.Vec3) m.Vec3 {
        return m.mad(m.mad(feet, dir, -0.9), m.rightOf(dir), -0.71);
    }
    fn roomFor(p: *const Play, at: m.Vec3) bool {
        const g = p.g;
        const elbow = 0.5;
        if (!p.clearOfSwing(at) or m.distXZ(at, g.pin()) < 1.5) return false;
        if (g.edge(.water, at.x, at.z) < elbow or g.edge(.bunker, at.x, at.z) < elbow) return false;
        for ([_]f32{ -1, 1 }) |side| if (m.distXZ(at, g.marker(side)) < 2 * elbow) return false;
        return !g.obstructed(at.x, at.z, elbow);
    }

    fn converse(p: *Play, script: talk.Script, stance: figure.Stance) void {
        p.talk = .{ .who = banter.host, .script = script, .passing = script.replies.len == 0 };
        p.stance = stance;
        p.enter(.chat);
        p.moveCamera(0, .{});
    }
    fn greet(p: *Play) void {
        if (p.rapport) |r| p.converse(r.onTee(), .ready) else p.enter(.aim);
    }
    fn hush(p: *Play, end: talk.Talk.End) void {
        const teeing = p.shot == null;
        if (end.reply) |i| {
            const reply = p.talk.?.script.replies[i];
            p.rapport.?.answer(reply.tone, teeing);
            p.quiet = reply.quiet;
        }
        p.talk = null;
        if (teeing) p.enter(.aim) else p.resolve();
        p.moveCamera(0, .{});
    }
    /// The one thing about the last shot worth bringing up.
    fn incident(p: *const Play) ?banter.Event {
        const s = p.shot orelse return null;
        switch (p.ball.fate) {
            .water => return .water,
            .out => return .out,
            .holed => return null,
            else => {},
        }
        if (s.mode.isPutt()) return if (m.distXZ(p.from, p.g.pin()) < gimme) .yip else null;
        if (s.whiffed or @abs(s.miss) > s.half) return .mishit;
        if (p.g.surface(p.ball.pos.x, p.ball.pos.z) == .bunker) return .sand;
        return if (s.pure()) .pure else null;
    }
    fn remark(p: *Play, e: banter.Event) ?talk.Script {
        const r = p.rapport orelse return null;
        if (p.quiet) return null;
        if (!p.had_words) {
            p.had_words = true;
            return r.onShot(e);
        }
        const said = p.asides.getPtr(e);
        defer said.* +|= 1;
        return banter.aside(e, said.*);
    }
    fn react(p: *Play) void {
        if (p.doneForToday()) return p.resolve();
        if (p.incident()) |e| if (p.remark(e)) |script| return p.converse(script, switch (e) {
            .water => .hide,
            .out => .search,
            .sand => .skyward,
            .mishit => .blame,
            .yip => .sink,
            .pure => .smug,
        });
        p.resolve();
    }

    fn celebrating(p: *const Play) bool {
        return p.ball.fate == .holed and p.phase != .flight and !p.doneForToday();
    }
    fn headingHome(p: *const Play) bool {
        return p.phase == .over and !p.celebrating();
    }
    pub fn addressing(p: *const Play) bool {
        return p.phase == .aim or p.phase == .meter;
    }
    fn odetteFrame(p: *const Play) figure.Frame {
        const golfer_at = p.actorFrame();
        const size = figure.Look.odette.size();
        if (p.celebrating()) {
            const at = m.mad(m.mad(golfer_at.o, golfer_at.x, 1.75), golfer_at.z, -0.35);
            return figure.Frame.standing(p.g.seat(at.x, at.z), m.sub(golfer_at.z, m.scale(golfer_at.x, 0.7)), size);
        }
        return figure.Frame.standing(p.beside, m.sub(golfer_at.o, p.beside), size);
    }
    fn animateOdette(p: *Play, dt: f32) void {
        const f = p.odetteFrame();
        const holed = p.ball.fate == .holed;
        const watching = !holed and (p.phase == .flight or p.phase == .settle);
        if (p.headingHome()) p.odette = .{};
        const over = p.overPar();
        const air: figure.Air = if (p.talk) |t| t.current().air else if (p.celebrating())
            (if (over <= -2) .startled else if (over > 0) .amused else .plain)
        else
            .plain;
        const focus: f32 = if (p.talk != null or watching) 1 else if (holed) 0.8 else 0;
        const to = m.sub(if (watching) p.ball.pos else p.actorFrame().o, f.o);
        p.odette.time = p.time + 3.1;
        talk.animate(&p.odette, to, m.yawOf(f.z), focus, if (p.talk) |*t| t else null, air, dt);
        p.odette.followBall(if (watching) to else null, dt);
    }
    pub fn overPar(p: *const Play) i32 {
        return @as(i32, @intCast(p.strokes)) - p.g.layout.par;
    }

    fn enter(p: *Play, phase: Phase) void {
        p.phase = phase;
        p.clock = 0;
    }
    fn say(p: *Play, s: [:0]const u8) void {
        p.call = s;
        p.call_age = 0;
    }

    pub fn update(p: *Play, dt: f32, in: Input) void {
        p.clock += dt;
        p.time += dt;
        p.call_age += dt;
        p.tickBits(dt);
        p.restless = m.lerp(p.restless, if (p.phase == .aim) 1 else 0, m.ease(18, dt));
        switch (p.phase) {
            .flyover => if (p.clock > flyover_time or in.hit(.a) or in.hit(.b)) p.greet(),
            .chat => if (p.talk.?.update(dt, in)) |end| p.hush(end),
            .aim => p.aim(dt, in),
            .meter => p.swingMeter(dt, in),
            .strike => {
                p.since_press += dt;
                if (p.since_press >= figure.Swing.contact) p.hit();
            },
            .flight => p.fly(dt),
            .settle => if (p.clock > @as(f32, if (p.celebrating()) cheer_time else settle_time) or (p.clock > 0.5 and in.hit(.a))) p.react(),
            .over => {},
        }
        p.animateOdette(dt);
        p.moveCamera(dt, in);
    }

    fn aim(p: *Play, dt: f32, in: Input) void {
        const rate: f32 = if (p.putting()) 0.16 else 0.42;
        p.yaw = m.wrapPi(p.yaw + in.move[0] * rate * dt);
        if (in.move[0] != 0 and p.rapport != null and !p.clearOfSwing(p.beside)) p.beside = p.sidelines();
        if (!p.putting() and in.step[1] != 0) {
            const next = p.club.next(-in.step[1]);
            if (next != p.club) {
                p.club = next;
                p.mode = .normal;
                audio.play(.tick);
            }
        }
        if (in.hit(.b)) {
            p.mode = p.mode.cycled(p.club, p.powers.*);
            audio.play(.blip);
        }
        if (in.hit(.a)) {
            p.meter.start();
            p.backswing = figure.Swing.address(p.time);
            p.contact = .{ 0, 0 };
            p.enter(.meter);
            audio.play(.tick);
        }
    }

    fn swingMeter(p: *Play, dt: f32, in: Input) void {
        if (!p.putting() and p.meter.stage != .closing) {
            for (&p.contact, in.move) |*c, mv| c.* = m.clamp(c.* + mv * dt * 3.2, -1, 1);
            const l = std.math.hypot(p.contact[0], p.contact[1]);
            if (l > 1) for (&p.contact) |*c| {
                c.* /= l;
            };
        }
        const closing = p.meter.stage == .closing;
        inline for (.{ .{ .a, swing.Press.a }, .{ .b, swing.Press.b } }) |pair| if (in.hit(pair[0])) {
            if (p.meter.press(pair[1])) audio.play(.tick);
        };
        p.meter.tick(dt, p.mode.pace());
        const wind_up: f32 = switch (p.meter.stage) {
            .rising, .falling_unset => p.meter.at,
            else => p.meter.power,
        };
        p.backswing = m.lerp(p.backswing, figure.Swing.windUp(p.putting(), wind_up), m.ease(16, dt));
        if (p.meter.stage == .closing and !closing) p.since_press = 0;
        if (p.meter.stage == .closing) p.since_press += dt;
        switch (p.meter.stage) {
            .idle => {
                p.contact = .{ 0, 0 };
                p.enter(.aim);
            },
            .done => {
                if (p.meter.whiffed) p.since_press = 0;
                p.commit();
                p.enter(.strike);
                audio.playAt(.whoosh, if (p.putting()) 0.1 else 0.5 * p.meter.power, 1);
            },
            else => {},
        }
    }

    fn commit(p: *Play) void {
        const lie = p.lie.feel().lie;
        p.shot = .{
            .club = p.club,
            .mode = p.mode,
            .yaw = p.yaw,
            .power = p.meter.power,
            .miss = p.meter.miss,
            .half = swing.meetHalf(p.club, p.mode, p.lie, p.who),
            .whiffed = p.meter.whiffed,
            .contact = p.contact,
            .spin = if (p.putting()) .none else p.meter.spin(),
            .lie = p.rng.range(lie[0], lie[1]),
        };
        if (p.mode == .power and !p.shot.?.pure()) p.powers.* -= 1;
    }

    fn hit(p: *Play) void {
        const s = p.shot.?;
        p.from = p.ball.pos;
        p.strokes += 1;
        p.ball.strike(swing.launch(s, p.who));
        p.pending_steps = 0;
        p.trail_gap = 0;
        p.enter(.flight);
        const loud = 0.35 + 0.65 * s.power;
        audio.playAt(switch (s.club.kind()) {
            .putter => .putt,
            .wood => .wood,
            .iron => .iron,
        }, loud, p.rng.range(0.96, 1.04));
        if (!s.mode.isPutt()) {
            const c = p.dirt();
            const n: usize = if (p.lie == .tee) 5 else 14;
            const first = p.bits.len;
            for (0..n) |_| p.spray(p.ball.pos, m.scale(p.aimDir(), 2.6), 2.2, 2.4, c, 0.06);
            for (p.bits.slice()[first..]) |*b| b.divot = true;
            const spin = s.spin.label();
            if (s.whiffed) p.say("Topped it...") else if (s.pure()) p.say("Nice Shot!") else if (@abs(s.miss) > s.half) p.say(if (s.miss > 0) "Hook!" else "Slice!") else if (spin.len > 0) p.say(spin);
        }
    }

    fn dirt(p: *const Play) rl.Color {
        return groundBit(p.g, p.ball.pos);
    }

    fn fly(p: *Play, dt: f32) void {
        const airborne_far = p.ball.airborne and p.clock > 1.2 and p.reach() > 120;
        p.pending_steps += dt * @as(f32, if (airborne_far) 1.35 else 1) / ball.step;
        while (p.pending_steps >= 1 and p.ball.fate == .moving) : (p.pending_steps -= 1) {
            const falling = -p.ball.vel.y;
            p.touch(p.ball.advance(p.g, p.wind), falling);
        }
        p.trail_gap -= dt;
        if (!p.putting() and p.trail_gap <= 0) {
            p.trail_gap = 0.03;
            if (p.trail.len == p.trail.capacity()) _ = p.trail.orderedRemove(0);
            p.trail.appendAssumeCapacity(p.ball.pos);
        }
        if (p.ball.fate == .moving) return;
        p.describe();
        p.enter(.settle);
    }

    fn touch(p: *Play, e: ball.Event, falling: f32) void {
        const at = p.ball.pos;
        const hard = m.clamp(falling / 22, 0.08, 1);
        switch (e) {
            .none => {},
            .bounce => {
                audio.playAt(.thud, hard * 0.8, 1);
                if (falling > 6) {
                    for (0..6) |_| p.spray(at, m.zero3, 1.3, 1.8, groundBit(p.g, at), 0.05);
                    p.puff(at, 0.9 * hard);
                }
            },
            .sand => {
                audio.playAt(.sand, 0.4 + hard * 0.6, 1);
                for (0..26) |_| p.spray(at, m.zero3, 1.8, 3.4, hex(p.g.layout.plate.sand), 0.075);
            },
            .splash => {
                audio.play(.splash);
                const top = v3(at.x, p.g.layout.water_y, at.z);
                for (0..44) |_| p.spray(top, m.zero3, 1.9, 6.2, hex(p.g.layout.plate.paper), 0.09);
            },
            .leaves => {
                audio.playAt(.leaves, 0.8, 1);
                for (0..16) |_| p.spray(at, m.scale(p.ball.vel, 0.12), 2.4, 0.8, hex(p.g.layout.plate.leaves[0][0]), 0.13);
            },
            .trunk => audio.playAt(.knock, 0.9, 1),
            .flag => audio.playAt(.knock, 0.8, 1.7),
            .cup => audio.play(.cup),
        }
    }

    fn describe(p: *Play) void {
        if (p.doneForToday()) {
            p.note = "";
            p.call = "";
            return;
        }
        const off = if (p.shot) |s| s.mode.isPutt() else false;
        p.note = switch (p.ball.fate) {
            .water => "Water hazard  +1",
            .out => "Out of bounds  +1",
            .holed => "",
            else => if (off) "" else ui.print(&p.note_buf, "{d:.0}y   {s}", .{ m.distXZ(p.from, p.ball.pos), p.g.surface(p.ball.pos.x, p.ball.pos.z).feel().name }),
        };
        if (p.ball.fate == .holed) {
            const par = p.g.layout.par;
            p.say(golfer.result(p.strokes, par).name);
            audio.play(if (p.strokes < par or p.strokes == 1) .fanfare else if (p.strokes == par) .good else .sour);
            if (p.strokes <= par) p.scatterLeaves();
        } else if (p.ball.fate != .rest) audio.play(.sour);
    }

    pub fn limit(p: *const Play) u32 {
        return @as(u32, p.g.layout.par) + @as(u32, @intCast(@min(4, p.practice_at orelse 4)));
    }

    fn doneForToday(p: *const Play) bool {
        if (p.ball.fate == .holed) return if (p.practice_at) |limit_at| p.overPar() >= limit_at else false;
        const penalty: u32 = @intFromBool(p.ball.fate == .out or p.ball.fate == .water);
        return p.strokes + penalty >= p.limit();
    }

    fn resolve(p: *Play) void {
        if (p.strokes + 2 <= p.g.layout.par and (p.ball.fate == .holed or
            (p.ball.fate == .rest and p.g.surface(p.ball.pos.x, p.ball.pos.z) == .green))) p.greens_hit = true;
        switch (p.ball.fate) {
            .holed => {
                p.phase = .over;
                return;
            },
            .water => {
                p.strokes += 1;
                p.ball = .{ .pos = p.dropFor(p.ball.dry) };
            },
            .out => {
                p.strokes += 1;
                p.ball = .{ .pos = p.from };
            },
            .rest => p.ball.airborne = false,
            .moving => unreachable,
        }
        p.ball.dry = p.ball.pos;
        if (p.strokes >= p.limit()) {
            p.strokes = p.limit();
            return p.enter(.over);
        }
        p.placeForShot();
        p.enter(.aim);
    }

    /// The nearest playable ground clear of the hazard, back toward where the shot came from.
    fn dropFor(p: *const Play, crossed: m.Vec3) m.Vec3 {
        const back = m.norm(m.flat(m.sub(p.from, crossed)));
        var at = crossed;
        for (0..400) |_| {
            if (p.g.edge(.water, at.x, at.z) > 2.5 and !p.g.out(at.x, at.z)) return p.g.seat(at.x, at.z);
            at = m.mad(at, back, 0.5);
            if (m.distXZ(at, p.from) < 1) return p.from;
        }
        return p.from;
    }

    fn spray(p: *Play, at: m.Vec3, push: m.Vec3, wide: f32, high: f32, c: rl.Color, size: f32) void {
        p.bits.append(.{
            .pos = m.add(at, v3(0, 0.08, 0)),
            .vel = m.add(push, v3(p.rng.signed() * wide, p.rng.range(0.4, 1) * high, p.rng.signed() * wide)),
            .life = p.rng.range(0.5, 1.1),
            .size = size * p.rng.range(0.6, 1.3),
            .color = c,
        }) catch {};
    }
    /// A ring of dust that rolls outward and is gone.
    fn puff(p: *Play, at: m.Vec3, size: f32) void {
        const plate = p.g.layout.plate;
        const c = gfx.mixColor(hex(plate.paper), hex(plate.path), 0.25);
        const n = 9;
        for (0..n) |i| {
            const a = std.math.tau * (@as(f32, @floatFromInt(i)) + 0.4 * p.rng.signed()) / n;
            p.bits.append(.{
                .pos = m.add(at, v3(@cos(a) * 0.25, 0.12, @sin(a) * 0.25)),
                .vel = v3(@cos(a) * 2.6 * size, 0.7 * size, @sin(a) * 2.6 * size),
                .life = p.rng.range(0.35, 0.65),
                .size = 0.30 * size * p.rng.range(0.7, 1.2),
                .color = c,
                .falls = 0,
            }) catch return;
        }
    }
    /// The course throws its own leaves in the air.
    fn scatterLeaves(p: *Play) void {
        const plate = p.g.layout.plate;
        const colors = [_]rl.Color{ hex(plate.leaves[0][0]), hex(plate.leaves[2][0]), hex(plate.leaves[2][1]), hex(plate.leaves[0][1]) };
        const at = p.g.pin();
        for (0..42) |i| {
            p.bits.append(.{
                .pos = m.add(at, v3(p.rng.signed() * 2.5, p.rng.range(0.4, 1.4), p.rng.signed() * 2.5)),
                .vel = v3(p.rng.signed() * 2.4, p.rng.range(4, 9), p.rng.signed() * 2.4),
                .life = p.rng.range(1.8, 3.6),
                .size = p.rng.range(0.065, 0.11),
                .color = colors[i % colors.len],
                .falls = 0.45,
                .leaf = true,
            }) catch return;
        }
    }
    fn tickBits(p: *Play, dt: f32) void {
        var i: usize = 0;
        while (i < p.bits.len) {
            const b = &p.bits.buffer[i];
            b.life -= dt;
            if (b.life <= 0) {
                _ = p.bits.swapRemove(i);
                continue;
            }
            b.vel.y -= 11 * b.falls * dt;
            b.vel = m.scale(b.vel, @exp(-2.2 * (1 - b.falls) * dt));
            b.pos = m.mad(b.pos, b.vel, dt);
            i += 1;
        }
    }

    fn moveCamera(p: *Play, dt: f32, in: Input) void {
        const at = p.ball.pos;
        const dir = p.aimDir();
        var eye: m.Vec3 = undefined;
        var look: m.Vec3 = undefined;
        var rate: f32 = 7;
        switch (p.phase) {
            .flyover => {
                const nodes = p.g.layout.bounds;
                const t = 1 - m.smoothstep(0, 1, p.clock / flyover_time);
                const along = t * @as(f32, @floatFromInt(nodes.len - 1));
                const i: usize = @min(@as(usize, @intFromFloat(along)), nodes.len - 2);
                const f = m.smoothstep(0, 1, along - @as(f32, @floatFromInt(i)));
                const c = p.g.seat(m.lerp(nodes[i].x, nodes[i + 1].x, f), m.lerp(nodes[i].z, nodes[i + 1].z, f));
                const pin = p.g.pin();
                look = m.mix(m.add(m.mad(at, dir, 30), v3(0, 1, 0)), pin, m.smoothstep(0.25, 0.95, t));
                eye = m.add(c, v3(0, 7 + 26 * t, 26 * t + 6));
                rate = 5;
            },
            .chat, .over => {
                if (p.celebrating()) return;
                // From behind the line, so the hole lies between the two of them.
                const me = p.actorFrame().o;
                const apart = m.flat(m.sub(p.beside, me));
                var back = m.rightOf(apart);
                if (m.dot(back, dir) > 0) back = m.scale(back, -1);
                const leaving = p.headingHome();
                const far = if (leaving) @max(3.25, 0.91 * m.len(apart)) else 3.85 + 0.34 * m.len(apart) - 0.22 * m.smoothstep(0, 7, p.clock);
                look = m.add(m.mix(me, p.beside, 0.5), v3(0, if (leaving) 1.28 else 0.87, 0));
                eye = m.add(m.mad(look, back, far), v3(0, if (leaving) 0.75 else 0.13, 0));
                rate = 5;
            },
            .aim, .meter, .strike => {
                if (p.phase == .aim and in.held.contains(.survey)) {
                    const t = p.target();
                    look = t;
                    eye = m.add(m.mad(t, dir, -20), v3(0, 24, 0));
                } else if (p.putting()) {
                    eye = m.add(m.mad(m.mad(at, dir, -6.2), m.rightOf(dir), 0.5), v3(0, 3 + @min(p.toPin() * 0.05, 1.4), 0));
                    look = lookPast(p.above(eye, lens_near), at, dir);
                } else {
                    eye = m.add(m.mad(m.mad(at, dir, -6.6), m.rightOf(dir), 0.1), v3(0, 2.7, 0));
                    look = lookPast(p.above(eye, lens_near), at, dir);
                }
            },
            .flight, .settle => {
                const putt = if (p.shot) |s| s.mode.isPutt() else false;
                look = m.add(at, v3(0, 0.4, 0));
                if (putt) {
                    eye = m.add(m.mad(at, dir, -4.2), v3(0, 2.6, 0));
                    rate = 2.4;
                } else if (p.phase == .flight and p.clock < 0.75) {
                    eye = p.cam.position;
                    const tee_view = lookPast(eye, p.from, dir);
                    look = m.mix(tee_view, look, 0.26 + 0.74 * m.smoothstep(0.60, 0.75, p.clock));
                    rate = 9;
                } else {
                    const travel = m.norm(m.flat(m.sub(at, p.from)));
                    const near = m.clamp(m.distXZ(at, p.from) * 0.09, 5, 13);
                    eye = m.add(m.mad(m.mad(at, travel, -near), m.rightOf(travel), near * 0.22), v3(0, near * 0.42, 0));
                    rate = if (p.phase == .settle) 2.6 else 3.6;
                }
                if (p.celebrating()) {
                    const a = p.yaw + std.math.pi + 0.5 + p.clock * 0.16;
                    look = m.add(p.standing(), v3(0, 1.02, 0));
                    eye = m.add(m.mad(look, m.heading(a), 4.9), v3(0, 0.15, 0));
                    rate = 6;
                }
            },
        }
        eye = p.above(eye, lens_near);
        const cut = dt == 0 or p.headingHome();
        const k = if (cut) 1 else m.ease(rate, dt);
        p.cam.position = p.above(m.mix(p.cam.position, eye, k), lens_near * 0.7);
        p.cam.target = m.mix(p.cam.target, look, if (cut) 1 else m.ease(rate * 1.7, dt));
    }

    fn above(p: *const Play, eye: m.Vec3, gap: f32) m.Vec3 {
        return v3(eye.x, @max(eye.y, p.g.heightAt(eye.x, eye.z) + gap), eye.z);
    }

    fn standing(p: *const Play) m.Vec3 {
        const at = m.mad(m.mad(p.g.pin(), p.aimDir(), -1.2), m.rightOf(p.aimDir()), -figure.stance);
        return p.g.seat(at.x, at.z);
    }

    fn actorFrame(p: *const Play) figure.Frame {
        if (p.celebrating())
            return figure.Frame.standing(p.standing(), m.heading(p.yaw + std.math.pi + 0.78), 1);
        if (p.phase == .chat or p.headingHome()) {
            const feet = stanceOn(p.g, p.from, m.rightOf(p.aimDir())).o;
            return figure.Frame.standing(feet, m.sub(p.beside, feet), 1);
        }
        const lie = if (p.phase == .flight or p.phase == .settle) p.from else p.ball.pos;
        return stanceOn(p.g, lie, m.rightOf(p.aimDir()));
    }

    pub fn castFocus(p: *const Play) m.Vec3 {
        if (p.headingHome()) return p.from;
        const pin = p.g.pin();
        if (p.ball.fate == .holed) return pin;
        const subject = switch (p.phase) {
            .flight => if (p.clock > 1) p.ball.pos else p.from,
            .flyover, .chat => p.from,
            .aim, .meter, .strike, .settle, .over => p.ball.pos,
        };
        if (m.distXZ(p.cam.target, pin) < 9 and m.distXZ(p.cam.target, subject) > 20) return pin;
        return subject;
    }

    fn clubPose(p: *const Play) figure.Swing {
        const amount = p.backswing;
        return switch (p.phase) {
            .flyover, .chat, .aim, .over => p.fidget(figure.Swing.back(figure.Swing.address(p.time))),
            .meter => if (p.meter.stage == .closing) figure.Swing.through(amount, p.since_press) else p.fidget(figure.Swing.back(amount)),
            .strike => figure.Swing.through(amount, p.since_press),
            .flight, .settle => figure.Swing.through(amount, figure.Swing.contact + (if (p.phase == .settle) 9 else p.clock)),
        };
    }

    /// A look down the line, then two waggles. It dies away once the swing starts.
    pub const fidget_period = 7.5;
    pub const look_held = [2]f32{ 1.8, 2.8 };
    fn fidget(p: *const Play, at_rest: figure.Swing) figure.Swing {
        const t = @mod(p.time, fidget_period);
        const look = m.smoothstep(look_held[0] - 0.5, look_held[0], t) * m.smoothstep(look_held[1] + 0.5, look_held[1], t);
        const waggle = @sin(std.math.pi * m.clamp((t - 4.3) / 1.1, 0, 1) * 2);
        var out = at_rest;
        out.watch = 0.82 * look * p.restless;
        out.hinge += 15 * waggle * waggle * p.restless;
        return out;
    }

    pub fn player(p: *const Play) figure.Rig {
        const pose: figure.Pose = if (p.celebrating())
            .{ .holed = .{ .t = p.clock, .over_par = p.overPar() } }
        else if (p.headingHome())
            .{ .stand = p.time }
        else if (p.talk) |t|
            .{ .heed = .{ .time = p.time, .since = p.clock, .stance = p.stance, .tone = t.tone(), .said = t.answered_for, .club = p.club } }
        else
            .{ .swing = .{ .s = p.clubPose(), .club = p.club } };
        return figure.rig(p.actorFrame(), pose);
    }

    pub fn drawActors(p: *const Play, r: *gfx.Renderer) void {
        const dir = p.aimDir();
        const right = m.rightOf(dir);
        const frame = p.actorFrame();
        const holed = p.ball.fate == .holed;
        if (p.rapport != null) figure.drawFolk(r, .odette, p.odetteFrame(), p.odette, p.g);
        if (!p.headingHome() and !holed and !p.putting()) {
            const spot = bagSpot(frame.o, dir);
            const up = p.g.normal(spot.x, spot.z);
            const side = m.norm(m.cross(right, up));
            figure.bag(r, .{ .o = p.g.seat(spot.x, spot.z), .x = side, .y = up, .z = m.cross(up, side) });
        }
        const far = m.len(m.sub(p.ball.pos, p.cam.position));
        const size = if (r.casting) figure.ball_radius else @max(figure.ball_radius, far * 0.0036);
        const center = figure.ballCenter(p.ball.pos, size);
        if (p.phase != .over and !holed and p.ball.fate != .water) {
            const glow = m.lerp(0.72, 0.94, m.smoothstep(5, 18, far));
            r.ball(center, size, gfx.selfLit(0xf0e6c8, glow));
        }
        const near_cup = p.putting() and p.toPin() < 7 or holed;
        if (!r.casting) r.ink(false);
        drawFlag(r, p.g.pin(), if (r.casting) 1 else @max(1, m.len(m.sub(p.g.pin(), p.cam.position)) / 62), near_cup, p.wind);
        if (holed) rl.gl.rlDisableBackfaceCulling();
        defer if (holed) rl.gl.rlEnableBackfaceCulling();
        for (p.bits.constSlice()) |b| {
            if (m.len(m.sub(b.pos, p.cam.position)) < 2.6) continue;
            const s = b.radius(center, size);
            if (s < 0.001) continue;
            const a = b.life * 7 + b.size * 90;
            const axis = v3(-@sin(a), @cos(a), 0);
            const turn = a * 0.74;
            const side = v3(@cos(a) * @sin(turn), @sin(a) * @sin(turn), @cos(turn));
            if (b.divot) {
                const sand = p.lie == .bunker;
                const long = s * @as(f32, if (sand) 0.86 else 1.35);
                const dye = if (sand) gfx.selfLit(p.g.layout.plate.sand, 0.48) else b.color;
                r.part(.leaf, m.mad(b.pos, axis, -long), m.scale(side, long * 0.42), m.scale(axis, long * 2), m.scale(m.cross(side, axis), long * 0.24), dye);
            } else if (b.leaf) {
                const pos = m.add(b.pos, v3(0.18 * @sin(0.62 * a), 0.06 * @cos(a), 0));
                r.part(.oak_leaf, pos, m.scale(side, s * 0.90), m.scale(axis, s * 1.15), m.scale(m.cross(side, axis), s), b.color);
            } else {
                r.part(.ball, b.pos, v3(@cos(a) * s * 1.3, @sin(a) * s * 1.3, 0), v3(-@sin(a) * s, @cos(a) * s, 0), v3(0, 0, s), b.color);
            }
        }
    }

    /// Marks that light and shadow leave alone.
    pub fn drawGuides(p: *const Play, r: *gfx.Renderer) void {
        const glow = 0.88;
        const pure = if (p.shot) |s| s.pure() else false;
        if (p.phase == .flight and pure and !p.putting() and p.clock < burst_time) p.drawBurst(r, glow);
        if (p.phase == .flight or p.phase == .settle) {
            const t = p.trail.constSlice();
            for (0..t.len -| 1) |i| {
                const age = @as(f32, @floatFromInt(i + 1)) / @as(f32, @floatFromInt(t.len));
                const w = 0.0021 * m.len(m.sub(t[i], p.cam.position)) * age;
                r.limb(t[i], t[i + 1], w, gfx.lit(gfx.mixColor(if (pure) ui.bliss else ui.gold, hex(p.g.layout.plate.paper), if (pure) 0.25 * age else age), glow));
            }
            return;
        }
        if (!p.addressing()) return;
        const dir = p.aimDir();
        if (p.putting()) {
            const n: usize = @intFromFloat(@min(p.reach(), p.toPin() + 2) / 0.7);
            for (1..@max(2, n)) |i| {
                const q = m.mad(p.ball.pos, dir, 0.7 * @as(f32, @floatFromInt(i)));
                if (m.distXZ(q, p.g.pin()) < 0.32) continue;
                const dot = m.add(p.g.seat(q.x, q.z), v3(0, 0.032, 0));
                r.ball(m.add(dot, v3(0, -0.018, 0)), 0.041, gfx.selfLit(0x5a5143, 0.84));
                r.ball(dot, 0.037, gfx.selfLit(0xf3e3ba, 1));
            }
            return;
        }
        const t = p.target();
        const size = @max(0.7, m.len(m.sub(t, p.cam.position)) * 0.017);
        const spin = p.time * 1.4;
        for (0..14) |i| {
            const a = spin + std.math.tau * @as(f32, @floatFromInt(i)) / 14;
            const b = a + 0.26;
            const q0 = p.guideAt(t.x + @cos(a) * size, t.z + @sin(a) * size);
            const q1 = p.guideAt(t.x + @cos(b) * size, t.z + @sin(b) * size);
            r.limb(m.add(q0, v3(0, 0.15, 0)), m.add(q1, v3(0, 0.15, 0)), size * 0.085, gfx.lit(ui.gold, glow));
        }
        const to_pin = m.sub(p.g.pin(), t);
        const clearance = @max(m.smoothstep(0.2, 1.05, @abs(m.dot(to_pin, m.rightOf(dir))) / size), m.smoothstep(12, 26, m.len(to_pin)));
        const bob = size * (m.lerp(0.14, 0.9, clearance) + 0.22 * clearance * @sin(p.time * 4));
        const tip = m.add(t, v3(0, bob, 0));
        const height = size * m.lerp(0.90, 1.5, clearance);
        for (0..4) |i| {
            const k = @as(f32, @floatFromInt(i)) / 4;
            r.limb(m.add(tip, v3(0, height * k, 0)), m.add(tip, v3(0, height * (k + 0.25), 0)), size * (0.10 + 0.42 * k), gfx.lit(ui.coral, glow));
        }
    }

    const burst_time = 0.30;
    /// Spokes thrown off a pure strike.
    fn drawBurst(p: *const Play, r: *gfx.Renderer, glow: f32) void {
        const t = p.clock / burst_time;
        const spokes = 11;
        const f = m.norm(m.sub(p.cam.target, p.cam.position));
        const right = m.rightOf(f);
        const up = m.cross(right, f);
        const at = m.add(p.from, v3(0, 0.12, 0));
        for (0..spokes) |i| {
            const a = std.math.tau * @as(f32, @floatFromInt(i)) / spokes + 0.2;
            const long: f32 = if (i % 2 == 0) 1.3 else 0.8;
            const dir = m.add(m.scale(right, @cos(a)), m.scale(up, @sin(a)));
            const near = m.mad(at, dir, long * m.lerp(0.25, 0.95, t));
            r.span(.cone, near, m.mad(at, dir, long * m.lerp(0.7, 1.0, @sqrt(t))), 0.036 * (1 - t), gfx.lit(if (i % 2 == 0) ui.cream else ui.bliss, glow));
        }
    }

    pub fn drawHud(p: *const Play) void {
        var buf: [64]u8 = undefined;
        if (p.phase == .flyover) {
            const a = m.smoothstep(0, 0.4, p.clock) * m.smoothstep(flyover_time, flyover_time - 0.5, p.clock);
            const cx = ui.wide / 2;
            ui.rect(0, 520, ui.wide, 116, ui.fade(ui.ink, 0.72 * a));
            ui.rect(0, 520, ui.wide, 4, ui.fade(ui.gold, a));
            const layout = p.g.layout;
            const yards = m.distXZ(p.g.tee(), p.g.pin());
            ui.text(.title, layout.name, cx, 558, 44, ui.fade(ui.cream, a), .center);
            if (layout.par > 0) ui.text(.body, ui.print(&buf, "Par {d}   {d:.0} yards", .{ layout.par, yards }), cx, 604, 24, ui.fade(ui.cream, a), .center);
            return;
        }
        if (p.phase == .over) return;
        if (p.talk) |t| return t.draw(p.time);
        if (p.phase == .settle and p.doneForToday()) return;
        if (p.ball.fate == .holed and p.phase == .settle) {
            const a = m.smoothstep(0.25, 0.4, p.clock);
            const drop = 14 * @exp(-14 * @max(0, p.clock - 0.25));
            ui.label(.title, p.call, ui.wide / 2, 566 - drop, 92, ui.fade(ui.gold, a), .center);
            return;
        }
        const d = p.toPin();
        ui.dark(18, 16, 196, 86, 0.80);
        ui.text(.title, "Shot", 32, 24, 25, ui.gold, .left);
        ui.text(.title, ui.print(&buf, "{d}", .{p.strokes + @intFromBool(p.addressing() or p.phase == .strike)}), 98, 22, 29, ui.cream, .center);
        ui.text(.body, ui.print(&buf, "Par {d}", .{p.g.layout.par}), 200, 27, 21, ui.cream, .right);
        ui.text(.body, "Pin", 32, 66, 20, ui.fade(ui.cream, 0.75), .left);
        ui.text(.title, if (p.putting()) ui.print(&buf, "{d:.0} ft", .{d * ground.feet}) else ui.print(&buf, "{d:.0}y", .{d}), 72, 63, 25, ui.cream, .left);
        const rise = p.g.pin().y - p.ball.pos.y;
        ui.text(.body, if (p.putting()) ui.print(&buf, "{s} {d:.0} in", .{ if (rise >= 0) "up" else "down", @abs(rise) * ground.inches }) else ui.print(&buf, "{s} {d:.0} ft", .{ if (rise >= 0) "up" else "down", @abs(rise) * ground.feet }), 200, 65, 20, ui.fade(ui.cream, 0.75), .right);

        if (!p.putting()) {
            const facing = m.yawOf(m.sub(p.cam.target, p.cam.position));
            const wx = ui.wide - 74;
            const blow = m.len(p.wind);
            ui.dark(ui.wide - 130, 16, 112, 108, 0.80);
            const strong = gfx.mixColor(ui.cream, ui.coral, m.smoothstep(6, 16, blow));
            if (blow > 0.5) ui.arrow(wx, 60, 27, m.yawOf(p.wind) - facing, strong) else ui.disc(wx, 60, 6, strong);
            ui.text(.title, ui.print(&buf, "{d:.0} mph", .{blow}), wx, 95, 20, ui.cream, .center);
        }

        if (p.call_age < 1.9) {
            const pop = 1 + 0.15 * @exp(-9 * p.call_age);
            const a = m.smoothstep(1.9, 1.5, p.call_age);
            const big: f32 = 36;
            ui.label(.title, p.call, ui.wide / 2, 47 - big * pop / 2, big * pop, ui.fade(ui.gold, a), .center);
        }
        if (p.phase == .settle and p.note.len > 0) {
            const a = m.smoothstep(0, 0.2, p.clock);
            ui.label(.title, p.note, ui.wide / 2, 560, 40, ui.fade(ui.cream, a), .center);
        }
        if (p.phase == .flight and p.clock > 0.4 and !p.shot.?.mode.isPutt()) {
            ui.label(.title, ui.print(&buf, "{d:.0}y", .{m.distXZ(p.from, p.ball.pos)}), ui.wide / 2, 636, 40, ui.cream, .center);
        }
        if (!p.addressing() and p.phase != .strike) return;
        if (p.phase == .aim and !p.putting()) if (ui.project(p.target(), p.cam)) |s| {
            const t = p.target();
            const tag = ui.print(&buf, "{d:.0}y", .{p.reach()});
            ui.label(.title, tag, s[0] + 36, s[1] - 34, 24, ui.cream, .left);
            var buf2: [24]u8 = undefined;
            const step = (t.y - p.ball.pos.y) * ground.feet;
            if (@abs(step) >= 1) ui.label(.body, ui.print(&buf2, "{s}{d:.0} ft", .{ if (step > 0) "+" else "-", @abs(step) }), s[0] + 36, s[1] - 10, 18, ui.cream, .left);
        };
        if (!p.putting()) p.drawMap();
        p.drawBar();
    }

    pub fn drawMap(p: *const Play) void {
        const s = p.map orelse return;
        const map = s.map orelse return;
        const crop = gfx.MapCrop.of(p.g.layout);
        const k = crop.scale() * m.lerp(1, 0.76, m.smoothstep(720, 940, ui.bottom()));
        const w = crop.width * k;
        const h = crop.height * k;
        const x = 30;
        const y = 126;
        ui.dark(x - 12, y - 12, w + 24, h + 24, 0.62);
        ui.image(map, .{ 0, 0, @floatFromInt(map.width), @floatFromInt(map.height) }, x, y, w, h);
        const b = crop.project(p.ball.pos, x, y, k);
        const t = crop.project(p.target(), x, y, k);
        const pin = crop.project(p.g.pin(), x, y, k);
        var fraction: f32 = 1;
        for (b, t, [2]f32{ x, y }, [2]f32{ x + w, y + h }) |start, end, lo, hi| {
            if (end < lo or end > hi) fraction = @min(fraction, (m.clamp(end, lo, hi) - start) / (end - start));
        }
        const tx = m.lerp(b[0], t[0], fraction);
        const ty = m.lerp(b[1], t[1], fraction);
        ui.line(b[0], b[1], tx, ty, 3, ui.fade(ui.ink, 0.45));
        ui.line(b[0], b[1], tx, ty, 1.6, ui.cream);
        ui.line(pin[0], pin[1] + 1, pin[0], pin[1] - 18, 3.5, ui.fade(ui.ink, 0.72));
        ui.line(pin[0], pin[1], pin[0], pin[1] - 17, 2, ui.cream);
        if (fraction == 1) {
            ui.disc(tx, ty, 5, ui.ink);
            ui.disc(tx, ty, 3.6, ui.gold);
        }
        ui.tri(.{ pin[0], pin[1] - 18 }, .{ pin[0] + 12, pin[1] - 14 }, .{ pin[0], pin[1] - 10 }, ui.beckon);
        ui.disc(b[0], b[1], 5, ui.ink);
        ui.disc(b[0], b[1], 3.6, ui.cream);
    }

    fn drawBar(p: *const Play) void {
        var buf: [64]u8 = undefined;
        const y = ui.bottom() - 114;
        const cx = ui.wide / 2;
        const half = @min(330, cx - 196);
        ui.dark(cx - half - 178, y, 164, 96, 0.84);
        ui.text(.title, p.club.spec().name, cx - half - 160, y + 10, 40, ui.cream, .left);
        const scale = if (p.putting()) ground.feet * p.reach() else p.reach();
        const range = ui.print(&buf, "{d:.0}{s}", .{ scale, if (p.putting()) " ft" else "y" });
        ui.text(.title, range, cx - half - 30, y + 18, 26, ui.gold, .right);
        const hot = p.mode == .power;
        ui.text(.body, if (hot) ui.print(&buf, "Power  x{d}", .{p.powers.*}) else p.mode.label(), cx - half - 160, y + 60, 23, if (hot) ui.coral else ui.fade(ui.cream, 0.85), .left);

        ui.dark(cx + half + 14, y, 164, 96, 0.84);
        const bx = cx + half + 60;
        ui.disc(bx, y + 48, 35, ui.fade(ui.sky, 0.35));
        ui.disc(bx, y + 48, 31, hex(0xb8a47e));
        ui.disc(bx - 2, y + 46, 28, ui.cream);
        for (0..4) |row| {
            const count: usize = if (row == 0 or row == 3) 3 else 4;
            for (0..count) |column| {
                const x = @as(f32, @floatFromInt(column)) * 11 - @as(f32, @floatFromInt(count - 1)) * 5.5;
                const top = y + 30 + @as(f32, @floatFromInt(row)) * 11;
                ui.disc(bx - 2 + x, top, 2.8, ui.fade(ui.faded, 0.29));
                ui.disc(bx - 1 + x, top + 1, 2.3, ui.cream);
            }
        }
        if (!p.putting()) ui.disc(bx + p.contact[0] * 20, y + 48 - p.contact[1] * 20, 6, ui.coral);
        const lie = p.lie.feel();
        ui.text(.title, if (lie.lie[0] == lie.lie[1]) ui.print(&buf, "{d:.0}%", .{lie.lie[1] * 100}) else ui.print(&buf, "{d:.0}-{d:.0}%", .{ lie.lie[0] * 100, lie.lie[1] * 100 }), bx + 78, y + 22, 23, if (lie.lie[0] < 0.9) ui.coral else ui.cream, .center);
        ui.text(.body, lie.name, bx + 78, y + 50, if (lie.name.len > 8) 18 else 21, ui.fade(ui.cream, 0.85), .center);

        const w = 2 * half - 36;
        const x1 = cx + half - 18;
        const span = 1 + swing.Meter.overrun;
        const mark = x1 - w * swing.Meter.overrun / span;
        const full = w / span;
        const top = y + 34;
        ui.dark(cx - half, y, 2 * half, 96, 0.84);
        ui.strip(x1 - w - 3, top - 3, w + 6, 34, ui.ink);
        const color = if (hot) ui.coral else ui.gold;
        const live = p.phase != .aim;
        const filled: f32 = switch (p.meter.stage) {
            .rising => p.meter.at,
            .falling_unset => 1,
            .falling, .closing, .done => p.meter.power,
            .idle => 0,
        };
        const cells = 40;
        for (0..cells) |i| {
            const u = @as(f32, @floatFromInt(i)) / cells;
            const sx = mark - (u + 1.0 / @as(f32, cells)) * full;
            const lit = live and u < filled;
            const nick = 3 * m.noise(@as(f32, @floatFromInt(i)) * 0.9, 2, 40);
            ui.rect(sx + 1.5, top + @max(0, nick), full / cells - 3, 28 - @abs(nick), if (lit) gfx.mixColor(color, ui.coral, u * 0.6) else ui.fade(ui.cream, if (i % (cells / 4) == cells / 4 - 1) 0.42 else 0.20));
        }
        ui.rect(mark, top, x1 - mark, 28, ui.fade(ui.cream, 0.10));
        const zone = swing.meetHalf(p.club, p.mode, p.lie, p.who) * full;
        ui.rect(mark - zone, top, 2 * zone, 28, ui.fade(ui.sky, 0.85));
        ui.rect(mark - swing.perfect * full, top - 3, 2 * swing.perfect * full, 34, ui.bliss);
        for (1..5) |i| {
            const q = @as(f32, @floatFromInt(i)) / 4;
            ui.text(.body, ui.print(&buf, "{d:.0}", .{scale * q}), mark - q * full, y + 66, 21, ui.fade(ui.cream, 0.75), .center);
        }
        if (p.putting() or p.toPin() < p.reach()) {
            const q = mark - full * m.clamp(p.toPin() / p.reach(), 0, 1);
            ui.line(q, top - 16, q, top + 1, 2.5, ui.cream);
            ui.tri(.{ q, top - 17 }, .{ q + 11, top - 12 }, .{ q, top - 7 }, ui.beckon);
        }
        if (live) {
            if (p.meter.stage != .rising and p.meter.stage != .falling_unset) {
                const q = mark - p.meter.power * full;
                ui.rect(q - 2, top - 6, 4, 40, ui.coral);
            }
            const c = mark - p.meter.at * full;
            ui.strip(c - 5, top - 8, 10, 44, ui.ink);
            ui.strip(c - 3, top - 6, 6, 40, ui.cream);
        }
        if (p.phase == .aim) {
            const prompts = [_]struct { [:0]const u8, [:0]const u8 }{
                .{ glyph(.a), "Swing" },
                .{ glyph(.b), if (p.putting()) "Length" else "Shot type" },
                .{ glyph(.survey), "Look ahead" },
            };
            var length: f32 = 0;
            for (prompts) |k| length += ui.keyWidth(k[0]) + 8 + ui.width(.body, k[1], 21) + 26;
            var kx = cx - (length - 26) / 2;
            ui.dark(kx - 14, y - 42, length + 2, 38, 0.72);
            for (prompts) |k| {
                kx += ui.key(k[0], kx, y - 36) + 8;
                ui.text(.body, k[1], kx, y - 34, 21, ui.cream, .left);
                kx += ui.width(.body, k[1], 21) + 26;
            }
        }
    }
};

/// How far below the middle of the screen the ball sits at address, as a share of the half-height.
const ball_drop = 0.44;
/// Pitches the lens so the ball clears the meter whatever the camera's height.
fn lookPast(eye: m.Vec3, at: m.Vec3, dir: m.Vec3) m.Vec3 {
    const down = std.math.atan2(eye.y - at.y, m.dot(m.sub(at, eye), dir));
    const pitch = down - std.math.atan(ball_drop * @tan(m.radians(fovy) / 2.0));
    return m.add(eye, m.add(m.scale(dir, 20 * @cos(pitch)), v3(0, -20 * @sin(pitch), 0)));
}

fn groundBit(g: *const ground.Ground, at: m.Vec3) rl.Color {
    const plate = g.layout.plate;
    return hex(switch (g.surface(at.x, at.z)) {
        .bunker => plate.sand,
        .path => plate.path,
        .water => plate.paper,
        .rough, .deep => plate.deep,
        else => plate.fairway,
    });
}

pub fn drawFlag(r: *gfx.Renderer, at: m.Vec3, size: f32, pulled: bool, wind: m.Vec3) void {
    r.part(.tube, m.add(at, v3(0, 0.004, 0)), v3(0.13, 0, 0), v3(0, 0.012, 0), v3(0, 0, 0.13), gfx.lit(ui.ink, 0.94));
    if (pulled) return;
    const k = size * 1.2;
    const top = m.add(at, v3(0, ball.flag_height * size, 0));
    for (0..5) |i| {
        const u = @as(f32, @floatFromInt(i)) / 5;
        r.limb(m.mix(at, top, u), m.mix(at, top, u + 0.2), 0.030 * k, if (i % 2 == 0) ui.paper else hex(0x5a3a4c));
    }
    const blow = m.len(wind);
    const dir = if (blow > 0.5) m.norm(wind) else v3(1, 0, 0);
    r.ball(top, 0.052 * k, hex(0xcf9249));
    r.part(.pennant, top, m.scale(dir, k), m.scale(m.up3, k), m.scale(m.rightOf(dir), k), gfx.selfLit(plates.beckon, 0.66));
}

test "Odette keeps out of the way: on dry turf, off the line and clear of the golfer, from any lie" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = powers_per_round;
    var rapport = banter.Rapport{};
    var p = Play.init(&g, &who, .greenhorn, &powers, 0);
    p.join(&rapport);
    var z: f32 = 4;
    while (z > -370) : (z -= 3) {
        var x: f32 = -60;
        while (x < 80) : (x += 4) {
            if (g.out(x, z) or g.edge(.water, x, z) < 2.5) continue;
            p.ball.pos = g.seat(x, z);
            p.placeForShot();
            errdefer std.debug.print("ball at {d:.0},{d:.0}\n", .{ x, z });
            try std.testing.expect(p.roomFor(p.beside));
            try std.testing.expect(@abs(m.wrapPi(m.yawOf(m.sub(p.beside, p.ball.pos)) - p.yaw)) > 0.5);
        }
    }
}

test "she stands nearer the better she knows you" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = powers_per_round;
    var last: f32 = 1e9;
    for (0..banter.arc + 1) |chapter| {
        var rapport = banter.Rapport{ .chapter = @intCast(chapter) };
        var p = Play.init(&g, &who, .greenhorn, &powers, 0);
        p.join(&rapport);
        const gap = m.distXZ(p.beside, p.ball.pos);
        try std.testing.expect(gap < last);
        last = gap;
        for (0..320) |_| {
            p.aim(0.05, .{ .move = .{ -1, 0 } });
            try std.testing.expect(p.roomFor(p.beside));
        }
    }
}

test "requesting quiet keeps the rest of the hole free of interruptions" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = powers_per_round;
    var rapport = banter.Rapport{};
    var p = Play.init(&g, &who, .greenhorn, &powers, 0);
    p.join(&rapport);
    p.greet();
    for (p.talk.?.script.replies, 0..) |reply, i| {
        if (!reply.quiet) continue;
        p.hush(.{ .reply = i });
        break;
    } else return error.NoQuietReply;
    try std.testing.expect(rapport.spoke);
    for (std.enums.values(banter.Event)) |e| try std.testing.expect(p.remark(e) == null);
    rapport.finish(0);
    p = Play.init(&g, &who, .greenhorn, &powers, 0);
    p.join(&rapport);
    try std.testing.expect(p.remark(.water) != null);
}

test "a pickup includes penalties and skips commentary and the score announcement" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = powers_per_round;
    var rapport = banter.Rapport{};
    for ([_]?i32{ null, 2 }) |threshold| {
        for ([_]ball.Fate{ .water, .out, .rest, .holed }) |fate| {
            var p = Play.init(&g, &who, .greenhorn, &powers, 0);
            p.join(&rapport);
            p.practice_at = threshold;
            p.shot = .{ .club = .w1, .mode = .normal, .yaw = 0, .power = 1, .half = 1 };
            p.strokes = p.limit() - @as(u32, @intFromBool(fate == .water or fate == .out));
            p.ball.fate = fate;
            p.enter(.settle);
            p.describe();
            const pickup = fate != .holed or threshold != null;
            try std.testing.expectEqual(pickup, p.doneForToday());
            try std.testing.expectEqual(pickup, p.call.len == 0 and p.note.len == 0);
            p.react();
            try std.testing.expectEqual(Phase.over, p.phase);
            try std.testing.expectEqual(p.limit(), p.strokes);
            try std.testing.expect(p.talk == null);
        }
    }
}

test "an incident stops play for a word, then play goes on from the right place" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    var who = golfer.Golfer{};
    var powers: u8 = powers_per_round;
    var rapport = banter.Rapport{};
    var p = Play.init(&g, &who, .greenhorn, &powers, 0);
    p.join(&rapport);
    const frame = 1.0 / 60.0;
    var yes = Input{};
    yes.pressed.insert(.a);
    p.update(frame, yes);
    try std.testing.expectEqual(Phase.chat, p.phase);
    for (0..60) |_| if (p.phase == .chat) p.update(frame, yes);
    try std.testing.expectEqual(Phase.aim, p.phase);
    try std.testing.expect(rapport.spoke);

    for (0..2) |round| {
        p.shot = .{ .club = .w1, .mode = .normal, .yaw = 0, .power = 1, .half = 1 };
        p.ball.fate = .out;
        p.enter(.settle);
        const strokes = p.strokes;
        for (0..60 * 60) |_| {
            p.update(frame, if (round == 0 and p.phase == .chat) yes else .{});
            if (p.phase == .chat) try std.testing.expectEqual(round == 0, p.talk.?.script.replies.len > 0);
            if (p.phase == .aim) break;
        }
        try std.testing.expectEqual(Phase.aim, p.phase);
        try std.testing.expectEqual(strokes + 1, p.strokes);
        try std.testing.expect(m.distXZ(p.ball.pos, g.tee()) < 0.01);
        try std.testing.expect(p.talk == null);
    }
}
