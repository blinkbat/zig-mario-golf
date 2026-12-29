const std = @import("std");
const rl = @import("raylib");
const m = @import("mathx.zig");
const gfx = @import("gfx.zig");
const ground = @import("ground.zig");
const figure = @import("figure.zig");
const audio = @import("audio.zig");
const ui = @import("ui.zig");
const play = @import("play.zig");
const save = @import("save.zig");
const input = @import("input.zig");
const talk = @import("talk.zig");
const social = @import("social.zig");
const banter = @import("banter.zig");
const Script = talk.Script;
const hex = gfx.hex;
const v3 = m.v3;

const Folk = struct {
    name: talk.Line,
    look: figure.Look,
    x: f32,
    z: f32,
    face: f32,
    member: ?social.Member = null,
};

pub const host = Folk{ .name = banter.host, .look = .odette, .x = 23.2, .z = -10.4, .face = -2.6 };
const folk = [_]Folk{host};
const indoors = [_]Folk{
    .{ .name = "Bram", .look = .bram, .x = -3.72, .z = -1.87, .face = 2.62, .member = .bram },
    .{ .name = "Nell", .look = .nell, .x = 3.92, .z = -1.84, .face = -2.57, .member = .nell },
};
fn people(g: *const ground.Ground) []const Folk {
    return if (g.layout.indoor) &indoors else &folk;
}

const Invitation = enum { play, decline };
const go_out = std.EnumArray(Invitation, talk.Reply).init(.{
    .play = .{ .tone = .brag, .say = "Yes, let's choose a course." },
    .decline = .{ .tone = .shrug, .say = "No thanks. Maybe later." },
});
fn odette(p: *const save.Progress) Script {
    if (p.rounds == 0) return .{ .replies = &go_out.values, .lines = &.{ "Oh, hello! I'm Odette. I was just about to put the scorecards away.", "There's still plenty of light. I can walk with you and keep score, if you'd like the company.", "How about a round of golf before the sun goes down?" } };
    if (p.rapport.warmth() == 1) return .{ .replies = &go_out.values, .lines = &.{"There you are! I've got a pencil behind my ear and a fresh scorecard. Ready for another round?"} };
    return .{ .replies = &go_out.values, .lines = &.{"Back for another round? I can come along if you'd like."} };
}

const clover = [2]f32{ -5.5, -29.5 };
const clover_reach = 1.1;
const clover_lines = [_]talk.Line{ "You found a four-leaf clover.", "You tuck it into your scorecard. You've gained a level!" };
const talk_reach = 2.7;
pub const speed = 6.2;
const body = 0.42;
const waist = v3(0, 0.95, 0);
const lens = struct {
    const pitch = m.radians(38);
    const distance = 16.4;
    /// Yards out from a roof where the lens starts to climb.
    const approach = 4;
    const climb_rate = 12.0;
};

pub const Outcome = union(enum) { none, tee_off, clover, chatted, door, journal };

pub const Hub = struct {
    g: *const ground.Ground,
    progress: *save.Progress,
    look: figure.Look,
    pos: m.Vec3,
    yaw: f32 = 0,
    gait: figure.Gait = .{},
    time: f32 = 0,
    cam: rl.Camera3D,
    talk: ?Open = null,
    speech: [@max(folk.len, indoors.len)]figure.Speech = @splat(.{}),

    const Subject = enum { invitation, last_hole, find, visit };
    const Open = struct { who: ?usize, about: Subject, t: talk.Talk };

    pub const breeze = v3(5, 0, 2);

    pub fn init(g: *const ground.Ground, progress: *save.Progress, look: figure.Look) Hub {
        var h = Hub{ .g = g, .progress = progress, .look = look, .pos = if (g.layout.indoor) g.seat(0, 2.65) else g.seat(8, -2), .cam = undefined };
        h.cam = .{ .position = m.zero3, .target = m.zero3, .up = m.up3, .fovy = 36, .projection = .perspective };
        h.moveCamera(0);
        return h;
    }

    pub fn outsideDoor(h: *Hub) void {
        h.pos = h.g.seat(0, -11.4);
        h.yaw = std.math.pi;
        h.moveCamera(0);
    }
    fn atDoor(h: *const Hub) bool {
        return if (h.g.layout.indoor) @abs(h.pos.x) < 1.9 and h.pos.z > 2.6 else @abs(h.pos.x) < 2.6 and h.pos.z < -10.2 and h.pos.z > -14;
    }
    pub fn update(h: *Hub, dt: f32, in: input.Input) Outcome {
        h.time += dt;
        const yaw = h.yaw;
        defer {
            const rate = m.wrapPi(h.yaw - yaw) / @max(dt, 0.001);
            h.gait.turn = m.lerp(h.gait.turn, m.clamp(rate * 0.072, -1, 1), m.ease(15, dt));
        }
        defer h.moveCamera(dt);
        defer h.animateFolk(dt);
        if (h.talk) |*open| {
            h.gait.travel(0, speed, dt);
            return if (open.t.update(dt, in)) |end| h.close(end) else .none;
        }
        if (in.hit(.survey)) return .journal;
        const push = v3(in.move[0], 0, -in.move[1]);
        const l = @min(1, m.len(push));
        const from = h.pos;
        if (l > 0.05) {
            const dir = m.norm(push);
            h.yaw += m.wrapPi(m.yawOf(dir) - h.yaw) * m.ease(14, dt);
            h.walk(m.scale(dir, speed * l * dt));
            const step = m.sub(h.pos, from);
            h.cam.target = m.add(h.cam.target, step);
            h.cam.position = m.add(h.cam.position, step);
        }
        // Animate the distance actually covered. Pressing into a wall
        // lets the actor settle rather than running on the spot.
        h.gait.travel(m.distXZ(from, h.pos), speed, dt);
        if (!h.progress.clover and std.math.hypot(h.pos.x - clover[0], h.pos.z - clover[1]) < clover_reach) {
            h.talk = .{ .who = null, .about = .find, .t = .{ .script = .{ .lines = &clover_lines } } };
            return .clover;
        }
        if (in.hit(.a) and h.atDoor()) {
            audio.play(.confirm);
            return .door;
        }
        if (in.hit(.a)) if (h.near()) |i| {
            h.address(i);
            audio.play(.confirm);
        };
        return .none;
    }

    fn address(h: *Hub, i: usize) void {
        const r = &h.progress.rapport;
        const f = people(h.g)[i];
        if (f.member) |who| {
            const v = h.progress.records.visits.get(who);
            h.talk = .{ .who = i, .about = .visit, .t = .{ .who = f.name, .script = v.script(who, (r.last orelse 0) < 0) } };
            return;
        }
        const news = r.atClub();
        h.talk = .{ .who = i, .about = if (news == null) .invitation else .last_hole, .t = .{
            .who = f.name,
            .script = news orelse odette(h.progress),
        } };
    }

    fn close(h: *Hub, end: talk.Talk.End) Outcome {
        const open = h.talk.?;
        h.talk = null;
        switch (open.about) {
            .find => return .none,
            .visit => {
                const i = end.reply orelse return .none;
                const who = indoors[open.who.?].member.?;
                h.progress.records.visits.getPtr(who).answer(open.t.script.replies[i].tone);
                return .chatted;
            },
            .invitation => {
                if (end.reply != @as(?usize, @intFromEnum(Invitation.play))) return .none;
                audio.play(.confirm);
                return .tee_off;
            },
            .last_hole => {
                const r = &h.progress.rapport;
                if (end.reply) |i| r.answer(open.t.script.replies[i].tone, false);
                r.heard();
                h.address(open.who.?);
                return .chatted;
            },
        }
    }

    fn animateFolk(h: *Hub, dt: f32) void {
        var gaze: f32 = 0;
        var listening: f32 = 0;
        for (people(h.g), 0..) |f, i| {
            const pose = &h.speech[i];
            const to = v3(h.pos.x - f.x, 0, h.pos.z - f.z);
            const angle = m.wrapPi(m.yawOf(to) - f.face);
            const distance = m.len(to);
            const near_face = m.smoothstep(talk_reach + 1.6, talk_reach, distance) * m.smoothstep(2.0, 1.0, @abs(angle));
            const talking = if (h.talk) |t| t.who == i else false;
            const focus: f32 = if (talking) 1 else near_face * 0.78;
            pose.time = h.time + @as(f32, @floatFromInt(i)) * 3.1;
            if (talking) {
                h.yaw += m.wrapPi(m.yawOf(m.scale(to, -1)) - h.yaw) * m.ease(12, dt);
                listening = 1;
                const eyes: f32 = switch (f.look) {
                    .bram => 1.49,
                    .nell => 1.68,
                    .odette => 2.32,
                    .greenhorn => unreachable,
                };
                const rise = h.g.heightAt(f.x, f.z) + eyes - h.pos.y - 1.47;
                gaze = m.clamp(std.math.atan2(rise, distance), -0.14, 0.24);
            }
            const said = if (talking) &h.talk.?.t else null;
            talk.animate(pose, to, f.face, focus, said, if (said) |t| t.current().air else .plain, dt);
        }
        h.gait.gaze = m.lerp(h.gait.gaze, gaze, m.ease(7, dt));
        h.gait.listening = m.lerp(h.gait.listening, listening, m.ease(9, dt));
    }

    fn near(h: *const Hub) ?usize {
        var best: ?usize = null;
        var reach: f32 = talk_reach;
        for (people(h.g), 0..) |f, i| {
            const d = std.math.hypot(f.x - h.pos.x, f.z - h.pos.z);
            if (d < reach) {
                reach = d;
                best = i;
            }
        }
        return best;
    }

    fn walk(h: *Hub, step: m.Vec3) void {
        for ([_]m.Vec3{ v3(step.x, 0, 0), v3(0, 0, step.z) }) |s| {
            const x = h.pos.x + s.x;
            const z = h.pos.z + s.z;
            if (!blocked(h.g, x, z)) h.pos = h.g.seat(x, z);
        }
    }

    fn moveCamera(h: *Hub, dt: f32) void {
        const pitch = clearPitch(h.g, h.pos);
        var look = m.add(h.pos, waist);
        var eye = m.mad(look, v3(0, @sin(pitch), @cos(pitch)), lens.distance);
        if (h.g.layout.indoor) {
            look = v3(h.pos.x * 0.39, 1.05, h.pos.z * 0.33 - 0.52);
            eye = m.add(look, v3(0, 6.1, 12.95));
        }
        if (h.talk) |open| if (open.who) |i| {
            const f = people(h.g)[i];
            const with = h.g.seat(f.x, f.z);
            const to_player = m.flat(m.sub(h.pos, with));
            if (h.g.layout.indoor) {
                const angle = std.math.atan2(to_player.x, to_player.z);
                const turn = if (@abs(angle) < 0.32) f.x else angle;
                const arc = m.lerp(1.48, if (f.look == .nell) 1.02 else 1.14, m.smoothstep(1, 2.5, m.len(to_player)));
                const azimuth = m.clamp(angle - std.math.copysign(arc, turn), -1.38, 1.38);
                look = m.add(m.mix(with, h.pos, 0.44), v3(0, if (f.look == .nell) 1.04 else 0.90, 0));
                const distance: f32 = if (f.look == .nell) 6.2 else 5.35;
                const wall = ground.lounge.half - 0.48;
                const dx = m.clamp(@sin(azimuth) * distance, -wall - look.x, wall - look.x);
                eye = m.add(look, v3(dx, 0.84, @sqrt(distance * distance - dx * dx)));
            } else {
                const angle = m.wrapPi(m.yawOf(to_player) - f.face);
                const arc = if (@abs(angle) < 1.72) @min(2.28, @abs(angle) + 0.84) else m.clamp(@abs(angle) - 0.84, 1.16, 2.08);
                const back = m.heading(f.face + std.math.copysign(arc, angle));
                const across = m.rightOf(back);
                const offset = m.dot(across, to_player) * 0.43;
                const framing = m.smoothstep(1.15, 2.35, m.len(to_player));
                const distance = m.lerp(4.66, 5.45, framing);
                look = m.add(m.mad(with, across, offset), v3(0, m.lerp(1.50, 1.32, framing) * f.look.size(), 0));
                eye = m.add(m.mad(with, back, distance), v3(0, 0.96, 0));
            }
        };
        const climb = m.smoothstep(lens.pitch, m.radians(82), pitch);
        const k = if (dt == 0) 1 else m.ease(m.lerp(5, lens.climb_rate, climb), dt);
        h.cam.target = m.mix(h.cam.target, look, k);
        h.cam.position = m.mix(h.cam.position, eye, k);
    }

    pub fn player(h: *const Hub) figure.Rig {
        const me = figure.Frame.standing(h.pos, m.heading(h.yaw), h.look.size());
        var gait = h.gait;
        gait.time = h.time;
        return figure.rig(me, .{ .walk = gait });
    }

    pub fn drawActors(h: *const Hub, r: *gfx.Renderer) void {
        for (people(h.g), 0..) |f, i| {
            const speech = h.speech[i];
            const at = h.g.seat(f.x, f.z);
            figure.drawFolk(r, f.look, figure.Frame.standing(at, m.heading(f.face), f.look.size()), speech, h.g);
        }
        if (!r.casting) r.ink(false);
        if (h.g.layout.indoor) return;
        play.drawFlag(r, h.g.pin(), 0.72, false, breeze);
        if (!h.progress.clover) {
            const at = h.g.seat(clover[0], clover[1]);
            for (0..4) |i| {
                const a = @as(f32, @floatFromInt(i)) * std.math.pi / 2 + 0.4;
                r.part(.ball, m.add(at, v3(@cos(a) * 0.12, 0.30, @sin(a) * 0.12)), v3(0.11, 0, 0), v3(0, 0.03, 0), v3(0, 0, 0.11), hex(0x9cc06a));
            }
            r.limb(at, m.add(at, v3(0, 0.30, 0)), 0.018, hex(0x6f8350));
            const twinkle = @max(0, @sin(h.time * 2.6));
            r.ball(m.add(at, v3(0.1, 0.52 + 0.1 * twinkle, 0)), 0.045 * twinkle, gfx.selfLit(0xf0e0a8, 0.95));
        }
    }

    pub fn drawHud(h: *const Hub) void {
        var buf: [48]u8 = undefined;
        const p = &h.progress.golfer;
        if (h.talk) |open| return open.t.draw(h.time);
        ui.dark(18, 16, 214, 72, 0.80);
        ui.text(.title, ui.print(&buf, "Level {d}", .{p.level}), 34, 24, 26, ui.gold, .left);
        ui.text(.body, ui.print(&buf, "{d:.0}y", .{p.driver()}), 216, 27, 22, ui.cream, .right);
        ui.bar(32, 58, 186, 18, p.climb(), ui.sky);
        const right = ui.wide - 200;
        ui.dark(right, 16, 182, 45, 0.82);
        const key = ui.key(input.glyph(.survey), right + 10, 26);
        ui.text(.title, "Club book", right + 20 + key, 26, 23, ui.cream, .left);
        if (h.atDoor()) {
            ui.dark(ui.wide / 2 - 108, 617, 216, 46, 0.9);
            _ = ui.key(input.glyph(.a), ui.wide / 2 - 94, 627);
            ui.text(.title, if (h.g.layout.indoor) "Step outside" else "Enter clubhouse", ui.wide / 2 + 18, 628, 23, ui.cream, .center);
        } else if (h.near()) |i| {
            const f = people(h.g)[i];
            const head = m.add(h.g.seat(f.x, f.z), v3(0, 2.45 * f.look.size(), 0));
            if (ui.project(head, h.cam)) |s| {
                const kw = ui.width(.body, f.name, 22) + 54;
                ui.dark(s[0] - kw / 2, s[1] - 38, kw + 8, 36, 0.85);
                const w = ui.key(input.glyph(.a), s[0] - kw / 2 + 7, s[1] - 33);
                ui.text(.body, f.name, s[0] - kw / 2 + w + 14, s[1] - 32, 22, ui.cream, .left);
            }
        }
    }
};

fn clearPitch(g: *const ground.Ground, at: m.Vec3) f32 {
    var pitch: f32 = lens.pitch;
    for (g.layout.buildings) |b| {
        const h = ground.Building.half(b.kind);
        const over = ground.Building.eaves(b.kind) + body;
        const behind = -(h[1] + over);
        const dz = at.z - b.z;
        const near = m.smoothstep(h[0] + over + lens.approach, h[0] + over, @abs(at.x - b.x)) * m.smoothstep(0, behind, dz);
        const foot = g.heightAt(b.x, b.z) - at.y;
        for (ground.Building.skyline(b.kind)) |edge| {
            const margin = body + speed / lens.climb_rate;
            const climb = std.math.atan2(foot + edge[1], @max(0.09, edge[0] - @min(dz, behind) - margin));
            pitch = @max(pitch, m.lerp(lens.pitch, climb, near));
        }
    }
    return pitch;
}

fn blocked(g: *const ground.Ground, x: f32, z: f32) bool {
    if (g.edge(.bounds, x, z) > -1 or g.edge(.water, x, z) < 0.7) return true;
    const clearance: f32 = if (g.layout.indoor) 1.22 else 2 * body;
    for (people(g)) |f| if (std.math.hypot(x - f.x, z - f.z) < clearance) return true;
    return g.obstructed(x, z, body);
}

test "the starter's invitations and discovery text fit the dialogue limits" {
    var p = save.Progress{};
    try odette(&p).checkText();
    p.rounds = 1;
    try odette(&p).checkText();
    p.rapport.chapter = banter.arc;
    try odette(&p).checkText();
    try (Script{ .lines = &clover_lines }).checkText();
}

test "Odette faces the listener and closes her bill when a line is skipped" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").club);
    defer g.deinit();
    var progress = save.Progress{};
    var h = Hub.init(&g, &progress, .greenhorn);
    const angle = host.face + 0.74;
    h.pos = m.mad(g.seat(host.x, host.z), m.heading(angle), 2);
    h.talk = .{ .who = 0, .about = .invitation, .t = .{ .script = .{ .lines = &.{"There you are."} } } };
    const dt = 1.0 / 60.0;
    for (0..60) |_| {
        _ = h.update(dt, .{});
        if (h.speech[0].jaw >= 0.25) break;
    }
    try std.testing.expect(h.speech[0].jaw >= 0.25);
    var skip = input.Input{};
    skip.pressed.insert(.a);
    _ = h.update(dt, skip);
    for (0..60) |_| _ = h.update(dt, .{});
    try std.testing.expectApproxEqAbs(@as(f32, 0), h.speech[0].jaw, 1e-3);
    try std.testing.expectApproxEqAbs(angle, host.face + h.speech[0].turn, 1e-3);
    try std.testing.expect(h.gait.gaze > 0);
    try std.testing.expectApproxEqAbs(@as(f32, 0), m.wrapPi(h.yaw - angle - std.math.pi), 1e-3);
    h.talk = null;
    for (0..60) |_| _ = h.update(dt, .{});
    try std.testing.expectApproxEqAbs(@as(f32, 0), h.gait.gaze, 1e-3);
}

test "Odette brings up the last hole once, then asks you out" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").club);
    defer g.deinit();
    var progress = save.Progress{ .rounds = 1 };
    progress.rapport.answer(.jab, true);
    progress.rapport.finish(1);
    var h = Hub.init(&g, &progress, .greenhorn);
    h.pos = g.seat(folk[0].x - 1.2, folk[0].z + 1.8);
    var a = input.Input{};
    a.pressed.insert(.a);
    _ = h.update(1.0 / 60.0, a);
    try std.testing.expectEqual(Hub.Subject.last_hole, h.talk.?.about);
    var outcome: Outcome = .none;
    for (0..60) |_| if (outcome == .none) {
        outcome = h.update(1.0 / 60.0, a);
    };
    try std.testing.expectEqual(Outcome.chatted, outcome);
    try std.testing.expectEqual(Hub.Subject.invitation, h.talk.?.about);
    try std.testing.expect(!progress.rapport.news);
    outcome = .none;
    for (0..60) |_| if (outcome == .none) {
        outcome = h.update(1.0 / 60.0, a);
    };
    try std.testing.expectEqual(Outcome.tee_off, outcome);
}

test "the dialogue camera keeps both people apart and the speaker clear of the booth" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").club);
    defer g.deinit();
    var progress = save.Progress{};
    var h = Hub.init(&g, &progress, .greenhorn);
    for (folk, 0..) |person, i| {
        const at = g.seat(person.x, person.z);
        h.address(i);
        for (0..72) |step| {
            const dir = m.heading(m.radians(5 * @as(f32, @floatFromInt(step))));
            for ([_]f32{ 2 * body, talk_reach }) |distance| {
                const p = m.mad(at, dir, distance);
                if (blocked(&g, p.x, p.z)) continue;
                h.pos = g.seat(p.x, p.z);
                h.moveCamera(0);
                const side = m.rightOf(m.sub(h.cam.target, h.cam.position));
                const speaker = m.dot(side, m.sub(at, h.cam.position));
                const listener = m.dot(side, m.sub(h.pos, h.cam.position));
                try std.testing.expect(speaker * listener < 0);
                try std.testing.expect(@abs(speaker - listener) > body);
                for (g.layout.buildings) |b| {
                    if (b.kind != .booth and b.kind != .lamp) continue;
                    const half = ground.Building.half(b.kind);
                    for (1..25) |k| {
                        const q = m.mix(at, h.cam.position, @as(f32, @floatFromInt(k)) / 24);
                        try std.testing.expect(@abs(q.x - b.x) > half[0] or @abs(q.z - b.z) > half[1]);
                    }
                }
            }
        }
    }
}

test "both clubhouse members stay in view from either side of the room" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").lounge);
    defer g.deinit();
    var progress = save.Progress{};
    var h = Hub.init(&g, &progress, .greenhorn);
    try std.testing.expect(h.atDoor() and !blocked(&g, h.pos.x, h.pos.z));
    for (indoors, 0..) |person, i| {
        const at = g.seat(person.x, person.z);
        h.address(i);
        for (0..72) |step| {
            const dir = m.heading(m.radians(5 * @as(f32, @floatFromInt(step))));
            for ([_]f32{ 1.23, 2, talk_reach - 0.01 }) |distance| {
                h.pos = m.mad(at, dir, distance);
                if (blocked(&g, h.pos.x, h.pos.z)) continue;
                try std.testing.expectEqual(i, h.near().?);
                h.moveCamera(0);
                const forward = m.norm(m.sub(h.cam.target, h.cam.position));
                const side = m.rightOf(forward);
                const up = m.cross(side, forward);
                try std.testing.expect(@abs(h.cam.position.x) < ground.lounge.half);
                try std.testing.expect(@abs(m.dot(side, m.sub(h.pos, at))) > 2 * body);
                for ([_]f32{ 0.8, if (person.look == .nell) 2.7 else 1.92 }) |y| {
                    const v = m.sub(m.add(at, v3(0, y, 0)), h.cam.position);
                    const top = m.dot(v, up) / (m.dot(v, forward) * @tan(m.radians(h.cam.fovy * 0.5)));
                    try std.testing.expect(top > -0.2 and top < 1);
                }
            }
        }
    }
}

test "the walking camera holds the player in the middle of the frame" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").club);
    defer g.deinit();
    var progress = save.Progress{ .clover = true };
    var h = Hub.init(&g, &progress, .greenhorn);
    const dt = 1.0 / 60.0;
    for ([_][2]f32{ .{ 1, 0 }, .{ 0, -1 }, .{ -1, 0 }, .{ -0.7, 0.7 }, .{ 0, 0 } }) |move| for (0..90) |_| {
        _ = h.update(dt, .{ .move = move });
        try std.testing.expect(m.len(m.sub(h.cam.target, m.add(h.pos, waist))) < 0.001);
    };
}

test "the walking camera climbs over a roof without a jump" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").club);
    defer g.deinit();
    const step = 0.05;
    for ([_][2]f32{ .{ 1, 0 }, .{ 0, 1 } }) |way| for (0..60) |lane| {
        const side = -30 + @as(f32, @floatFromInt(lane));
        var last: ?f32 = null;
        for (0..1200) |i| {
            const along = -30 + step * @as(f32, @floatFromInt(i));
            const x = way[0] * along + way[1] * side;
            const z = way[1] * along + way[0] * side;
            if (blocked(&g, x, z)) {
                last = null;
                continue;
            }
            const pitch = clearPitch(&g, g.seat(x, z));
            try std.testing.expect(pitch >= lens.pitch and pitch < std.math.pi / 2.0);
            if (last) |before| try std.testing.expect(@abs(pitch - before) < m.radians(2));
            last = pitch;
        }
    };
}

test "the camera clears the back eave before a running golfer reaches the wall" {
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").club);
    defer g.deinit();
    var progress = save.Progress{ .clover = true };
    var h = Hub.init(&g, &progress, .greenhorn);
    for (g.layout.buildings) |b| {
        if (b.kind != .clubhouse) continue;
        var mesh = gfx.Builder{};
        defer mesh.deinit();
        @import("scenery.zig").building(&mesh, b.kind, g.seat(b.x, b.z));
        const p = mesh.pos.items;
        for ([_]f32{ -5, 0, 5 }) |x| {
            h.pos = g.seat(b.x + x, b.z - 16);
            h.moveCamera(0);
            for (0..70) |_| {
                _ = h.update(1.0 / 30.0, .{ .move = .{ 0, -1 } });
                const from = m.add(h.pos, v3(0, 1.5, body));
                try expectVisible(p, from, h.cam.position);
            }
        }
    }
}

test "no roof hides a player who walks beside or behind it" {
    const scenery = @import("scenery.zig");
    var g = try ground.Ground.init(std.testing.allocator, &@import("courses.zig").club);
    defer g.deinit();
    var progress = save.Progress{};
    var h = Hub.init(&g, &progress, .greenhorn);
    for (g.layout.buildings) |b| {
        if (ground.Building.skyline(b.kind).len == 0) continue;
        var mesh = gfx.Builder{};
        defer mesh.deinit();
        scenery.building(&mesh, b.kind, g.seat(b.x, b.z));
        const p = mesh.pos.items;
        for (0..36) |j| for (0..36) |i| {
            const x = b.x - 14 + 0.8 * @as(f32, @floatFromInt(i));
            const z = b.z - 18 + 0.8 * @as(f32, @floatFromInt(j));
            if (z > b.z + ground.Building.half(b.kind)[1] or blocked(&g, x, z)) continue;
            h.pos = g.seat(x, z);
            h.moveCamera(0);
            for ([_]m.Vec3{ waist, v3(0, 1.6, 0) }) |part| {
                const from = m.add(h.pos, part);
                errdefer std.debug.print("{s} hides {d:.1},{d:.1} at height {d}\n", .{ @tagName(b.kind), x, z, part.y });
                try expectVisible(p, from, h.cam.position);
            }
        };
    }
}

fn expectVisible(p: []const f32, from: m.Vec3, eye: m.Vec3) !void {
    const ray = m.sub(eye, from);
    var k: usize = 0;
    while (k < p.len) : (k += 9) {
        try std.testing.expect(!crosses(from, ray, .{ v3(p[k], p[k + 1], p[k + 2]), v3(p[k + 3], p[k + 4], p[k + 5]), v3(p[k + 6], p[k + 7], p[k + 8]) }));
    }
}

fn crosses(from: m.Vec3, ray: m.Vec3, tri: [3]m.Vec3) bool {
    const e1 = m.sub(tri[1], tri[0]);
    const e2 = m.sub(tri[2], tri[0]);
    const q = m.cross(ray, e2);
    const det = m.dot(e1, q);
    if (@abs(det) < 1e-7) return false;
    const s = m.sub(from, tri[0]);
    const u = m.dot(s, q) / det;
    const r = m.cross(s, e1);
    const v = m.dot(ray, r) / det;
    const t = m.dot(e2, r) / det;
    return u >= 0 and v >= 0 and u + v <= 1 and t > 0 and t < 1;
}

test "everyone can be reached on foot, and so can the clover" {
    const courses = @import("courses.zig");
    const alloc = std.testing.allocator;
    var g = try ground.Ground.init(alloc, &courses.club);
    defer g.deinit();
    const cell = 0.4;
    const side = 256;
    const seen = try alloc.alloc(bool, side * side);
    defer alloc.free(seen);
    @memset(seen, false);
    var queue = std.ArrayList([2]usize).init(alloc);
    defer queue.deinit();
    const world = struct {
        fn of(i: usize) f32 {
            return (@as(f32, @floatFromInt(i)) - side / 2) * cell;
        }
    }.of;
    var progress = save.Progress{};
    const spawn = Hub.init(&g, &progress, .greenhorn).pos;
    try std.testing.expect(!blocked(&g, spawn.x, spawn.z));
    const sx: usize = @intFromFloat(@round(spawn.x / cell) + side / 2);
    const sz: usize = @intFromFloat(@round(spawn.z / cell) + side / 2);
    try queue.append(.{ sx, sz });
    seen[sz * side + sx] = true;
    var head: usize = 0;
    while (head < queue.items.len) : (head += 1) {
        const q = queue.items[head];
        for ([_][2]i32{ .{ 1, 0 }, .{ -1, 0 }, .{ 0, 1 }, .{ 0, -1 } }) |d| {
            const i: usize = @intCast(@as(i32, @intCast(q[0])) + d[0]);
            const j: usize = @intCast(@as(i32, @intCast(q[1])) + d[1]);
            if (i == 0 or j == 0 or i >= side - 1 or j >= side - 1 or seen[j * side + i] or blocked(&g, world(i), world(j))) continue;
            seen[j * side + i] = true;
            try queue.append(.{ i, j });
        }
    }
    const reached = struct {
        fn within(items: []const [2]usize, x: f32, z: f32, r: f32) bool {
            for (items) |q| if (std.math.hypot(world(q[0]) - x, world(q[1]) - z) < r) return true;
            return false;
        }
    }.within;
    for (folk) |f| try std.testing.expect(reached(queue.items, f.x, f.z, talk_reach));
    try std.testing.expect(reached(queue.items, clover[0], clover[1], clover_reach));
}
