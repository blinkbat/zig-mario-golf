const std = @import("std");
const rl = @import("raylib");
const m = @import("mathx.zig");
const gfx = @import("gfx.zig");
const swing = @import("swing.zig");
const gravity = @import("ball.zig").gravity;
const cloth = @import("tailoring.zig");
const drape = @import("drape.zig");
const Ground = @import("ground.zig").Ground;
const Tone = @import("talk.zig").Tone;
const v3 = m.v3;
const hex = gfx.hex;

pub const Look = enum {
    greenhorn,
    odette,
    bram,
    nell,

    pub fn size(l: Look) f32 {
        return if (l == .odette) 1.16 else 1;
    }
};
const night = hex(cloth.night);
const pale = gfx.selfLit(0xebd088, 0.90);
const mustard = cloth.mustard;
const brass = cloth.brass;
const leather = cloth.leather;
const binding = cloth.binding;

/// How far in front of the feet the ball sits at address.
pub const stance = 0.94;
pub const ball_radius: f32 = 0.075;
pub fn ballCenter(at: m.Vec3, radius: f32) m.Vec3 {
    return m.add(at, v3(0, radius * 0.9, 0));
}

fn clubTip(grip: m.Vec3, line: m.Vec3) m.Vec3 {
    return m.mad(grip, line, club_length);
}
const pivot = v3(0, 1.15, 0.08);
const hand_reach = 0.56;
const arm_segment = 0.305;
const hood_origin = v3(0, 0.80, 0.02);
fn hoodAt(body: Frame, torso: Frame, nod: f32) m.Vec3 {
    const lean = m.dot(body.z, torso.y) / m.dot(body.y, body.y);
    const lift = m.smoothstep(0.22, 0.38, @sin(nod) - lean);
    const clear = m.add(m.scale(body.y, 0.055), m.scale(body.z, 0.092));
    return m.mad(torso.at(hood_origin), clear, lift);
}
fn shoulderAt(side: f32) m.Vec3 {
    return v3(side * 0.17, 0.40, 0.02);
}
const down = m.norm(m.sub(v3(0, 0.05, stance), pivot));
const across = v3(0, down.z, -down.y);
const club_length = m.len(m.sub(v3(0, 0.05, stance), pivot)) - hand_reach;

/// Angles in degrees; positive is the backswing side, and zero is the ball.
pub const Swing = struct {
    arms: f32 = 0,
    hinge: f32 = 0,
    transfer: f32 = 0,
    tuck: f32 = 0,
    watch: f32 = 0,
    load: f32 = 0,
    flutter: f32 = 0,

    pub const contact = 0.26;
    const top = 104;
    pub fn windUp(putting: bool, power: f32) f32 {
        return m.lerp(0.055, if (putting) 0.20 else 1, power);
    }
    pub fn address(t: f32) f32 {
        return windUp(false, 0) + 0.009 * @sin(2.2 * t);
    }
    pub fn back(amount: f32) Swing {
        return .{
            .arms = top * amount,
            .hinge = 90 * m.smoothstep(0.14, 1, amount),
            .tuck = 0.095 * m.smoothstep(0.32, 0.10, amount),
        };
    }
    /// `t` seconds after the impact press, from a backswing of `amount`.
    pub fn through(amount: f32, t: f32) Swing {
        const start = back(amount);
        // The hips lead, then arms, then wrists. Twice the time and powers
        // on the way out keep both angular velocities continuous at impact.
        const t_norm = t / contact;
        const u = m.clamp(if (t_norm < 1) t_norm else (3 - t_norm) / 2, 0, 1);
        const q = if (t_norm < 1) u else u * u;
        const sign: f32 = if (t_norm < 1) 1 else -1;
        const effort = m.smoothstep(0.20, 0.92, amount);
        const settle = m.smoothstep(2.15, 4.2, t_norm);
        return .{
            .arms = sign * start.arms * (1 - q * q) * (1 - 0.055 * settle),
            .hinge = sign * start.hinge * (1 - q * q * q) * (1 - 0.09 * settle),
            .transfer = m.smoothstep(0, 0.82, t_norm) * m.smoothstep(0, 1, amount),
            .tuck = start.tuck * m.smoothstep(0.80, 0, t_norm),
            .watch = m.smoothstep(1.18, 2.62, t_norm),
            .load = effort * m.smoothstep(0.11, 0.76, t_norm) * m.smoothstep(1.55, 0.84, t_norm),
            .flutter = effort * m.smoothstep(0.60, 1.42, t_norm) * m.smoothstep(3.35, 1.65, t_norm),
        };
    }

    fn arc(deg: f32) m.Vec3 {
        const a = m.radians(deg);
        return m.add(m.scale(down, @cos(a)), v3(@sin(a), 0, 0));
    }

    const Stroke = struct {
        grip: m.Vec3,
        line: m.Vec3,
        normal: m.Vec3,
        tip: m.Vec3,
        hips: m.Vec3,
        twist: f32,
        bow: f32,
        nod: f32,
        follow: f32,

        fn palm(s: Stroke, side: f32) m.Vec3 {
            return m.mad(s.grip, s.line, side * 0.065);
        }
    };

    fn stroke(s: Swing, club: swing.Club) Stroke {
        const putting = club == .putter;
        const a = s.arms;
        const high = m.smoothstep(30, top, @abs(a));
        const follow = m.smoothstep(-30, -top, a);
        const shift = if (putting) 0 else s.transfer;
        const wrap = if (putting) 0 else follow * s.watch;
        const c = @cos(0.46 * wrap);
        const k = @sin(0.46 * wrap);
        const shaft = arc(if (putting) a else a + s.hinge - 21 * wrap);
        const line = v3(shaft.x, shaft.y * c + shaft.z * k, shaft.z * c - shaft.y * k);
        const face: f32 = switch (club.kind()) {
            .wood => 0.021,
            .putter => 0.025,
            .iron => 0.008,
        };
        const hosel = v3(ball_radius + face, 0, -0.050);
        var grip = m.mad(m.mad(pivot, arc(a), hand_reach), hosel, m.smoothstep(60, 0, @abs(a)));
        // Wrap the hands behind the shoulder, clear of the hood at both extremes.
        grip.z -= 0.28 * high + s.tuck;
        return .{
            .grip = grip,
            .line = line,
            .normal = m.sub(m.scale(across, c), m.scale(down, k)),
            .tip = clubTip(grip, line),
            .hips = v3(0.045 * high - 0.125 * follow - 0.04 * shift, 0.66 + 0.045 * high - 0.026 * s.load, if (putting) -0.08 else -0.10),
            .twist = m.radians(a * @as(f32, if (putting) 0.40 else 0.78)) - 0.10 * shift,
            .bow = if (putting) 0.36 else 0.32 - 0.21 * high + 0.045 * s.load,
            .nod = m.lerp(if (putting) 0.63 else 0.52, if (putting) 0.31 else -0.08, s.watch),
            .follow = m.lerp(follow, 1, 0.16 * shift * shift),
        };
    }
};

const Leg = struct {
    foot: m.Vec3,
    socket: m.Vec3,
    yaw: f32,
    roll: f32 = 0,

    const thigh = 0.29;
    const shin = 0.23;
    const ankle = v3(0, 0.125, 0);
    const sole = cloth.sole_height;
    const toe = cloth.toe_reach;
    const heel = cloth.heel_reach;

    fn rest(side: f32) Leg {
        return .{
            .foot = v3(side * 0.13, sole, 0.02),
            .socket = v3(side * 0.10, 0, 0),
            .yaw = if (side < 0) -0.15 else 0.12,
        };
    }

    fn boot(l: Leg, body: Frame) Frame {
        return body.turned(l.foot, l.yaw, l.roll);
    }

    fn walking(l: Leg, body: Frame, g: *const Ground) Frame {
        var flat = l;
        flat.roll = 0;
        const anchor = flat.planted(body, g, 0);
        return anchor.turned(v3(0, l.foot.y - sole, 0), 0, l.roll);
    }

    fn floor(roll: f32) f32 {
        const pivot_z: f32 = if (roll > 0) toe else -heel;
        return sole * @cos(roll) + pivot_z * @sin(roll);
    }

    fn blend(a: Leg, b: Leg, t: f32, lift: f32) Leg {
        if (t <= 0) return a;
        if (t >= 1) return b;
        const roll = m.lerp(a.roll, b.roll, t);
        var foot = m.mix(a.foot, b.foot, t);
        foot.y = floor(roll) + m.lerp(a.foot.y - floor(a.roll), b.foot.y - floor(b.roll), t) + lift * 4 * t * (1 - t);
        return .{ .foot = foot, .socket = m.mix(a.socket, b.socket, t), .yaw = m.lerp(a.yaw, b.yaw, t), .roll = roll };
    }

    fn address(putting: bool) [2]Leg {
        const width: f32 = if (putting) 0.17 else 0.21;
        var legs = [2]Leg{ rest(-1), rest(1) };
        legs[0].foot = v3(-width, sole, -0.085);
        legs[1].foot = v3(width, sole, -0.085);
        return legs;
    }

    fn contact(g: *const Ground, point: m.Vec3) m.Vec3 {
        return g.seat(point.x, point.z);
    }

    fn planted(l: Leg, body: Frame, g: *const Ground, release: f32) Frame {
        const flat = l.boot(body);
        const tip = contact(g, flat.at(v3(0, -sole, toe)));
        const back = contact(g, flat.at(v3(0, -sole, -heel)));
        const right = contact(g, flat.at(v3(0.10, -sole, 0.07)));
        const left = contact(g, flat.at(v3(-0.10, -sole, 0.07)));
        const z = m.norm(m.sub(tip, back));
        const y = m.norm(m.cross(m.sub(right, left), z));
        const seat = Frame{ .o = tip, .x = m.cross(z, y), .y = y, .z = z };
        const turn = seat.turned(m.zero3, -0.35 * release, 0.70 * release);
        return turn.turned(v3(0, sole, -toe), 0, 0);
    }

    fn hipAt(l: Leg, body: Frame, hips: m.Vec3, joint: m.Vec3) m.Vec3 {
        const desired = body.at(m.add(hips, l.socket));
        return socketAt(desired, joint, thigh + shin, m.len(body.y));
    }

    fn socketAt(desired: m.Vec3, joint: m.Vec3, reach: f32, size: f32) m.Vec3 {
        const delta = m.sub(desired, joint);
        const length = m.len(delta);
        const limit = (reach - 0.003) * size;
        const cushion = 0.016 * size;
        if (length <= limit - cushion) return desired;
        const bend = @max(0, limit + cushion - length);
        return m.mad(joint, delta, (limit - bend * bend / (4 * cushion)) / length);
    }
};

pub const Gait = struct {
    phase: f32 = 0,
    pace: f32 = 0,
    weight: f32 = 0,
    time: f32 = 0,
    gaze: f32 = 0,
    listening: f32 = 0,
    turn: f32 = 0,
    moving: bool = false,
    transition: ?Transition = null,

    const Transition = struct {
        legs: [2]Leg,
        support: usize,
        strength: f32,
        offset: m.Vec3,
        t: f32 = 0,

        const gather = 0.14;
        const finish = 0.31;
        const restart = 0.08;
    };

    pub fn travel(g: *Gait, distance: f32, speed: f32, dt: f32) void {
        const moving = distance > 0;
        if (moving != g.moving and (g.transition != null or !moving)) {
            const legs = [2]Leg{ g.step(0), g.step(1) };
            const support: usize = if (legs[0].foot.y <= Leg.sole) 0 else if (legs[1].foot.y <= Leg.sole) 1 else @intFromBool(legs[1].foot.z > legs[0].foot.z);
            g.transition = .{ .legs = legs, .support = support, .strength = g.weight * g.pace, .offset = g.braking() };
        }
        g.moving = moving;
        if (g.transition) |*change| {
            change.t += dt;
            if (change.t >= @as(f32, if (moving) Transition.restart else Transition.finish)) g.transition = null;
        }
        if (moving) {
            g.pace = m.clamp(distance / (dt * speed), 0, 1);
            g.phase = @mod(g.phase + distance / strideLength(g.pace), 1);
        }
        g.weight = if (!moving and g.transition == null) 0 else m.lerp(g.weight, if (moving) 1 else 0, m.ease(if (moving) 22 else 15, dt));
    }

    pub fn strideLength(pace: f32) f32 {
        return m.lerp(1.00, 3.14, pace);
    }

    fn braking(g: Gait) m.Vec3 {
        const change = g.transition orelse return m.zero3;
        var hips = m.scale(change.offset, m.smoothstep(Transition.restart, 0, change.t));
        if (g.moving) return hips;
        const brake = hold(change.t, 0, 0.085, 0.115, 0.28) * change.strength;
        const shift = hold(change.t, 0.11, 0.18, 0.21, Transition.finish) * change.strength;
        hips.x += (0.023 * brake - 0.046 * shift) * @as(f32, if (change.support == 0) -1 else 1);
        hips.y -= 0.055 * brake;
        return hips;
    }

    fn load(g: Gait) m.Vec3 {
        const phase = g.phase * std.math.tau;
        const rest = v3(0.024 + 0.019 * @sin(g.time * 0.63), 0.008 * @sin(g.time * 2.1), 0);
        const stride = v3(-0.035 * @cos(phase), -0.015 + (0.015 - 0.050 * g.pace) * @cos(2 * phase), 0);
        return m.add(m.mix(rest, stride, g.weight), g.braking());
    }

    fn step(g: Gait, side: usize) Leg {
        const change = g.transition orelse return g.cycleStep(side);
        const leg = change.legs[side];
        if (g.moving) return leg.blend(g.cycleStep(side), m.smoothstep(0, Transition.restart, change.t), 0);
        const rest = (Gait{}).cycleStep(side);
        const lift = @min(0.071, 0.33 * @abs(leg.foot.z - rest.foot.z));
        if (side != change.support) return leg.blend(rest, m.smoothstep(0, Transition.gather, change.t), lift);
        var flat = leg;
        flat.foot.y = Leg.sole;
        flat.roll = 0;
        const planted = leg.blend(flat, m.smoothstep(0, 0.073, change.t), 0);
        return planted.blend(rest, m.smoothstep(Transition.gather, Transition.finish, change.t), lift);
    }

    fn cycleStep(g: Gait, side: usize) Leg {
        var leg = Leg.rest(if (side == 0) -1 else 1);
        leg.foot.z += (1 - g.weight) * @as(f32, if (side == 0) 0.061 else -0.048);
        if (side == 0) leg.yaw -= (1 - g.weight) * 0.13;
        // Travel exactly backwards at ground speed while planted. Smoothly
        // recover the lost distance in the air without a hitch at touch-down.
        const cycle = @mod(g.phase + @as(f32, if (side == 0) 0 else 0.5), 1);
        const length = strideLength(g.pace);
        const plant = 0.255 / length;
        const u = m.clamp((cycle - plant) / (1 - 2 * plant), 0, 1);
        const arc = @sin(u * std.math.pi);
        const air = g.weight * arc * arc;
        const swing_phase = @cos(u * std.math.pi);
        const roll = air * (0.20 + 0.64 * swing_phase) * (1 + 0.8 * g.pace);
        const v = 1 - 2 * u;
        const recovery = u - u * (1 - u) * v * v * v;
        leg.foot.z += g.weight * (length * (recovery - cycle) - 0.125) - 0.092 * g.pace * air * (1 + swing_phase);
        leg.foot.y = Leg.floor(roll) + air * (0.052 + 0.07 * g.pace);
        leg.roll = roll;
        leg.socket.y = -0.085 * g.weight;
        leg.socket.z = (-0.118 - 0.020 * @sin(cycle * std.math.tau)) * g.weight;
        return leg;
    }
};

/// What Odette lets show.
pub const Air = enum {
    plain,
    amused,
    startled,
    moved,

    const Bearing = struct { chin: f32 = 0, stretch: f32 = 0, crest: f32 = 0, lid: f32 = 0, shake: f32 = 0, perch: f32 = 0 };
    fn bearing(a: Air) Bearing {
        return switch (a) {
            .plain => .{},
            .amused => .{ .chin = 1, .crest = 0.25, .lid = 0.85 },
            .startled => .{ .stretch = 1, .crest = 1 },
            .moved => .{ .chin = -0.9, .lid = 0.4 },
        };
    }
};

pub const Speech = struct {
    air: Air = .plain,
    bearing: Air.Bearing = .{},
    time: f32 = 0,
    turn: f32 = 0,
    focus: f32 = 0,
    withdraw: f32 = 0,
    jaw: f32 = 0,
    nod: f32 = 0,
    planted_yaw: f32 = 0,
    pivot_angle: f32 = 0,
    step: f32 = 0,
    plume_turn: f32 = 0,
    plumes: f32 = 0,
    fan: f32 = 0,
    tracking: f32 = 0,
    mantle_yaw: f32 = 0,
    mantle_speed: f32 = 0,

    fn look(s: Speech) f32 {
        return m.clamp(s.turn - s.pivot(), -1.27, 1.27);
    }

    fn shoulders(s: Speech) f32 {
        return s.pivot() + 0.20 * s.look();
    }

    fn drape(s: *Speech, dt: f32) void {
        const target = s.shoulders();
        const offset = s.mantle_yaw - target;
        const damping = 8;
        const frequency = 11;
        const stiffness = frequency * frequency + damping * damping;
        const decay = @exp(-damping * dt);
        const a = decay * @cos(frequency * dt);
        const b = decay * @sin(frequency * dt) / frequency;
        s.mantle_yaw = target + a * offset + b * (s.mantle_speed + damping * offset);
        s.mantle_speed = a * s.mantle_speed - b * (stiffness * offset + damping * s.mantle_speed);
    }

    fn hem(s: Speech) [4]f32 {
        const lag = m.clamp(s.shoulders() - s.mantle_yaw, -1, 1);
        const lift = @min(1, @abs(s.mantle_speed) * 0.16);
        const step = s.footfall(1).lift + s.footfall(-1).lift;
        const flare = 0.18 * s.fan + 0.65 * step;
        return .{ 0.041 * lag, 0.017 * lift, flare + 0.068 * lift, 0.36 * flare + 0.11 * lift };
    }

    pub fn followBall(s: *Speech, ball_from_feet: ?m.Vec3, dt: f32) void {
        const correction = if (ball_from_feet) |ball| blk: {
            const elevation = std.math.atan2(ball.y - 1.98 * Look.odette.size(), m.len(m.flat(ball)));
            break :blk m.clamp(-elevation - 0.09, -0.64, 0.54) - s.focus * 0.225;
        } else 0;
        s.tracking = m.lerp(s.tracking, correction, m.ease(10, dt));
    }

    pub fn face(s: *Speech, angle: f32, dt: f32) void {
        s.turn = m.lerp(s.turn, angle, m.ease(9, dt));
        s.plume_turn = m.lerp(s.plume_turn, s.turn, m.ease(8, dt));
        if (s.step == 0) {
            const reach = angle - s.planted_yaw;
            const target = if (@abs(angle) < 0.56) 0 else if (@abs(reach) > 1.18) angle - std.math.copysign(@as(f32, 0.72), reach) else s.planted_yaw;
            s.pivot_angle = m.clamp(target, s.planted_yaw - 1.8, s.planted_yaw + 1.8);
        }
        if (s.pivot_angle == s.planted_yaw) return;
        if (s.bearing.perch > 0) {
            s.bearing.perch = @max(0, s.bearing.perch - dt * 6);
            return;
        }
        s.step += 2.4 * dt;
        if (s.step >= 1) {
            s.planted_yaw = s.pivot_angle;
            s.step = 0;
        }
    }

    pub fn feel(s: *Speech, air: Air, dt: f32) void {
        var to = air.bearing();
        // With nobody to attend to, a heron stands on one leg.
        to.perch = if (s.focus < 0.2 and s.step == 0 and s.planted_yaw == 0 and s.pivot_angle == 0) 1 else 0;
        to.shake = if (air == .amused and s.air != .amused) 1 else s.bearing.shake * @exp(-0.8 * dt);
        s.air = air;
        inline for (std.meta.fields(Air.Bearing)) |field| {
            const rate = if (comptime std.mem.eql(u8, field.name, "stretch") or std.mem.eql(u8, field.name, "crest")) 13 else 5;
            const now = &@field(s.bearing, field.name);
            now.* = m.lerp(now.*, @field(to, field.name), m.ease(rate, dt));
        }
        s.bearing.shake = to.shake;
        s.plumes = m.lerp(s.plumes, s.bearing.crest, m.ease(12, dt));
        s.fan = m.lerp(s.fan, s.bearing.stretch + 0.26 * s.bearing.shake, m.ease(7, dt));
        s.drape(dt);
    }

    fn pivot(s: Speech) f32 {
        return m.lerp(s.planted_yaw, s.pivot_angle, m.smoothstep(0, 1, s.step));
    }

    fn footfall(s: Speech, side: f32) struct { yaw: f32, lift: f32 } {
        const stride = s.pivot_angle - s.planted_yaw;
        const lead = stride * side > 0;
        const u = if (lead) m.smoothstep(0, 0.5, s.step) else m.smoothstep(0.5, 1, s.step);
        return .{ .yaw = m.lerp(s.planted_yaw, s.pivot_angle, u), .lift = 0.33 * u * (1 - u) * @min(1, @abs(stride)) };
    }
};

test "the mantle lags the turn, swings through and settles at the same rate for different frame times" {
    var a = Speech{ .turn = 1 };
    var b = a;
    for (0..6) |_| a.drape(1.0 / 60.0);
    for (0..3) |_| b.drape(1.0 / 30.0);
    try std.testing.expectApproxEqAbs(a.mantle_yaw, b.mantle_yaw, 0.0001);
    try std.testing.expect(a.mantle_yaw > 0 and a.mantle_yaw < a.shoulders());
    a.drape(0.18);
    try std.testing.expect(a.mantle_yaw > a.shoulders());
    a.drape(2);
    for (a.hem()) |d| try std.testing.expectApproxEqAbs(@as(f32, 0), d, 0.0001);
}

test "Odette tracks a high drive, lowers her bill for a putt and returns her attention to the golfer" {
    var pose = Speech{ .focus = 1 };
    for (0..30) |_| pose.followBall(v3(2, 16, 14), 1.0 / 60.0);
    try std.testing.expect(0.225 + pose.tracking < 0);
    const high = pose.tracking;
    pose.followBall(v3(0, 0, 3), 1.0 / 60.0);
    try std.testing.expect(pose.tracking > high and pose.tracking < 0);
    for (0..30) |_| pose.followBall(v3(0, 0, 3), 1.0 / 60.0);
    try std.testing.expect(pose.tracking > 0);
    for (0..60) |_| pose.followBall(null, 1.0 / 60.0);
    try std.testing.expectApproxEqAbs(@as(f32, 0), pose.tracking, 0.001);
}

test "Odette plants one foot while the other turns, then steps back into place" {
    for ([_]f32{ -2.75, 2.75 }) |angle| {
        var pose = Speech{ .bearing = .{ .perch = 1 } };
        for ([_]f32{ angle, 0 }) |target| {
            for (0..60) |_| {
                pose.face(target, 1.0 / 60.0);
                pose.feel(.plain, 1.0 / 60.0);
                const left = pose.footfall(-1);
                const right = pose.footfall(1);
                try std.testing.expect(left.lift == 0 or (right.lift == 0 and pose.bearing.perch == 0));
                try std.testing.expect(pose.pivot() >= @min(left.yaw, right.yaw) and pose.pivot() <= @max(left.yaw, right.yaw));
                try std.testing.expect(@abs(target - pose.plume_turn) >= @abs(target - pose.turn));
            }
            const yaw = pose.footfall(1).yaw;
            try std.testing.expectEqual(yaw, pose.footfall(-1).yaw);
            try std.testing.expect(if (target == 0) yaw == 0 else target * yaw > 0);
            try std.testing.expectApproxEqAbs(pose.turn, pose.plume_turn, 0.01);
        }
    }
}

test "a widening glance turns the feet again before the neck has to twist" {
    for ([_]f32{ -1, 1 }) |s| {
        var pose = Speech{ .focus = 1 };
        for ([_]f32{ 1.21, 2.88, -2.88, 0 }) |target| {
            for (0..90) |_| {
                const before = pose;
                pose.face(target * s, 1.0 / 60.0);
                pose.feel(.plain, 1.0 / 60.0);
                const a = pose.footfall(-1);
                const b = pose.footfall(1);
                try std.testing.expect(a.lift == 0 or b.lift == 0);
                try std.testing.expect(@abs(pose.look()) < std.math.pi / 2.0);
                for ([_]f32{ -1, 1 }) |foot| {
                    if (pose.footfall(foot).lift == 0 and before.footfall(foot).lift == 0)
                        try std.testing.expectApproxEqAbs(before.footfall(foot).yaw, pose.footfall(foot).yaw, 1e-5);
                }
            }
            try std.testing.expectApproxEqAbs(target * s, pose.pivot() + pose.look(), 0.01);
        }
        try std.testing.expectEqual(@as(f32, 0), pose.planted_yaw);
    }
}

/// How Greenhorn takes what just happened.
pub const Stance = enum { ready, hide, search, skyward, blame, sink, smug };

pub const Heed = struct {
    time: f32,
    since: f32,
    stance: Stance,
    tone: ?Tone = null,
    said: f32 = 0,
    club: swing.Club,

    /// One attitude, written with the club in the right hand.
    const Act = struct {
        free: m.Vec3 = v3(-0.36, 0.77, 0.03),
        grip: m.Vec3 = v3(0.43, 0.88, 0.20),
        raise: f32 = 0.12,
        lean: f32 = 0.08,
        hips: m.Vec3 = m.zero3,
        bow: f32 = 0,
        nod: f32 = -0.10,
        yaw: f32 = 0,
        tilt: f32 = 0,
        squint: f32 = 0,
        /// Mirrors the hands, so the one with something to say is on the camera's side.
        lefty: bool = false,

        fn inHand(a: Act, club: swing.Club) Held {
            const line = v3(@sin(a.lean), -@cos(a.raise) * @cos(a.lean), @sin(a.raise) * @cos(a.lean));
            return .{ .grip = a.grip, .line = line, .normal = v3(0, @sin(a.raise), @cos(a.raise)), .club = club };
        }

        fn blend(a: Act, b: Act, k: f32) Act {
            var out: Act = undefined;
            inline for (std.meta.fields(Act)) |field| @field(out, field.name) = switch (field.type) {
                m.Vec3 => m.mix(@field(a, field.name), @field(b, field.name), k),
                bool => @field(a, field.name),
                else => m.lerp(@field(a, field.name), @field(b, field.name), k),
            };
            return out;
        }
    };
    fn taken(s: Stance) Act {
        return switch (s) {
            .ready => .{},
            .hide => .{ .lefty = true, .free = v3(-0.12, 1.43, 0.50), .bow = 0.18, .nod = 0.52, .tilt = -0.10, .squint = 0.9, .hips = v3(0, -0.03, 0) },
            .search => .{ .lefty = true, .free = v3(-0.10, 1.57, 0.36), .bow = 0.06, .nod = -0.12, .yaw = -0.62, .squint = 0.7 },
            .skyward => .{ .lefty = true, .free = v3(-0.36, 0.55, -0.05), .bow = -0.10, .nod = -0.62, .tilt = 0.10, .squint = 0.8 },
            .blame => .{ .grip = v3(0.33, 1.00, 0.43), .raise = 2.81, .lean = -0.12, .nod = -0.31, .yaw = 0.36, .tilt = 0.20 },
            .sink => .{ .free = v3(0.32, 0.88, 0.31), .grip = v3(0.38, 0.84, 0.28), .bow = 0.44, .nod = 0.46, .tilt = 0.12, .hips = v3(0.03, -0.08, -0.05), .squint = 0.6 },
            .smug => .{ .lefty = true, .free = v3(-0.34, 0.74, 0.12), .hips = v3(0.055, 0, 0), .bow = -0.13, .nod = -0.26, .yaw = 0.30, .tilt = -0.15, .squint = 0.35 },
        };
    }
    fn spoken(t: Tone) Act {
        return switch (t) {
            .brag => .{ .free = v3(-0.05, 1.05, 0.30), .bow = -0.14, .nod = -0.30, .yaw = 0.16, .tilt = -0.08, .squint = 0.2 },
            .jab => .{ .grip = v3(0.31, 1.10, 0.44), .raise = 1.77, .lean = -0.12, .bow = 0.09, .nod = -0.08, .tilt = 0.20, .squint = 0.5 },
            .shrug => .{ .free = v3(-0.57, 1.03, 0.22), .hips = v3(0, 0.02, 0), .nod = 0.10, .yaw = 0.30, .tilt = 0.24 },
        };
    }
    fn act(h: Heed) Act {
        const stance_ = taken(h.stance);
        var settled = Act.blend(.{ .lefty = stance_.lefty }, stance_, m.smoothstep(0.15, 0.75, h.since));
        if (h.stance == .blame) {
            const inspect = hold(h.since, 0.72, 1.18, 1.52, 2.20);
            settled.lean += 0.19 * inspect;
            settled.raise -= 0.15 * inspect;
            settled.yaw += 0.19 * hold(h.since, 0.83, 1.29, 1.61, 2.24);
            settled.squint += 0.49 * inspect;
        }
        var out = if (h.tone) |t| settled.blend(spoken(t), m.smoothstep(0, 0.32, h.said)) else settled;
        out.bow += 0.012 * @sin(h.time * 2.1);
        if (out.lefty) {
            out.free.x = -out.free.x;
            out.grip.x = -out.grip.x;
            out.lean = -out.lean;
        }
        return out;
    }
    fn mood(h: Heed) Mood {
        if (h.tone) |t| return if (t == .brag) .glad else .calm;
        return switch (h.stance) {
            .hide, .sink, .skyward => .low,
            .smug => .glad,
            else => .calm,
        };
    }
};

test "both hands stay within reach of the shoulders in every attitude" {
    const body = Frame{ .o = m.zero3, .x = v3(1, 0, 0), .y = m.up3, .z = v3(0, 0, 1) };
    for (std.enums.values(Stance)) |stance_| for ([_]?Tone{ null, .brag, .jab, .shrug }) |tone| for (0..11) |i| {
        const h = Heed{ .time = 0, .since = 2, .stance = stance_, .tone = tone, .said = 0.04 * @as(f32, @floatFromInt(i)), .club = .w1 };
        const a = h.act();
        const torso = body.turned(m.add(v3(0, 0.70, 0), a.hips), 0, a.bow);
        errdefer std.debug.print("{s} {?}\n", .{ @tagName(stance_), tone });
        try std.testing.expect(m.len(m.sub(a.free, torso.at(shoulderAt(if (a.lefty) 1 else -1)))) <= 2 * arm_segment);
        try std.testing.expect(m.len(m.sub(a.grip, torso.at(shoulderAt(if (a.lefty) -1 else 1)))) <= 2 * arm_segment);
        try std.testing.expect(clubTip(a.grip, a.inHand(h.club).line).y > -0.05);
    };
}

test "raising the club to inspect a mishit and answering never flips the wrist" {
    for (std.enums.values(Tone)) |tone| {
        var previous = Heed.taken(.ready).inHand(.w1);
        for (0..180) |i| {
            const t = @as(f32, @floatFromInt(i)) / 60;
            const h = Heed{ .time = t, .since = t, .stance = .blame, .tone = tone, .said = @max(0, t - 2.4), .club = .w1 };
            const held = h.act().inHand(h.club);
            try std.testing.expect(m.dot(held.line, previous.line) > 0.97);
            try std.testing.expect(m.dot(held.normal, previous.normal) > 0.97);
            try std.testing.expectApproxEqAbs(@as(f32, 0), m.dot(held.line, held.normal), 1e-5);
            previous = held;
        }
    }
}

pub const Pose = union(enum) {
    stand: f32,
    walk: Gait,
    swing: struct { s: Swing, club: swing.Club },
    heed: Heed,
    holed: struct { t: f32, over_par: i32 },
};

pub const Frame = struct {
    o: m.Vec3,
    x: m.Vec3,
    y: m.Vec3,
    z: m.Vec3,

    pub fn standing(feet: m.Vec3, facing: m.Vec3, size: f32) Frame {
        const f = m.norm(m.flat(facing));
        return .{ .o = feet, .x = m.scale(m.rightOf(f), size), .y = v3(0, size, 0), .z = m.scale(f, size) };
    }
    fn visible(f: Frame, r: *const gfx.Renderer) bool {
        return r.visible(f.o, 4 * m.len(f.y));
    }
    fn at(f: Frame, p: m.Vec3) m.Vec3 {
        return m.add(f.o, m.add(m.scale(f.x, p.x), m.add(m.scale(f.y, p.y), m.scale(f.z, p.z))));
    }
    /// Re-centred on `p`, turned right by `yaw`, then nodded down by `nod` (radians).
    pub fn turned(f: Frame, p: m.Vec3, yaw: f32, nod: f32) Frame {
        const z = m.add(m.scale(f.z, @cos(yaw)), m.scale(f.x, @sin(yaw)));
        const x = m.sub(m.scale(f.x, @cos(yaw)), m.scale(f.z, @sin(yaw)));
        return .{
            .o = f.at(p),
            .x = x,
            .y = m.add(m.scale(f.y, @cos(nod)), m.scale(z, @sin(nod))),
            .z = m.sub(m.scale(z, @cos(nod)), m.scale(f.y, @sin(nod))),
        };
    }
    fn tilted(f: Frame, angle: f32) Frame {
        var result = f;
        result.x = m.sub(m.scale(f.x, @cos(angle)), m.scale(f.y, @sin(angle)));
        result.y = m.add(m.scale(f.y, @cos(angle)), m.scale(f.x, @sin(angle)));
        return result;
    }
    fn span(f: Frame, r: *gfx.Renderer, unit: gfx.Unit, a: m.Vec3, b: m.Vec3, radius: f32, c: rl.Color) void {
        r.span(unit, f.at(a), f.at(b), radius * m.len(f.y), c);
    }
    fn solid(f: Frame, r: *gfx.Renderer, unit: gfx.Unit, p: m.Vec3, s: m.Vec3, c: rl.Color) void {
        r.part(unit, f.at(p), m.scale(f.x, s.x), m.scale(f.y, s.y), m.scale(f.z, -s.z), c);
    }
};

pub fn drawFolk(r: *gfx.Renderer, l: Look, f: Frame, speech: Speech, g: *const Ground) void {
    if (!f.visible(r)) return;
    switch (l) {
        .greenhorn => unreachable,
        .bram, .nell => member(r, f, speech, l == .nell),
        .odette => odette(r, f, speech, g),
    }
}

/// A curling part of length `long` that sets off along `toward` and bends to `bend`.
fn curl(r: *gfx.Renderer, f: Frame, unit: gfx.Unit, at: m.Vec3, toward: m.Vec3, bend: m.Vec3, long: f32, c: rl.Color) void {
    const y = m.norm(toward);
    const x = m.norm(m.sub(bend, m.scale(y, m.dot(bend, y))));
    const turn = struct {
        fn of(g: Frame, d: m.Vec3, k: f32) m.Vec3 {
            return m.scale(m.add(m.scale(g.x, d.x), m.add(m.scale(g.y, d.y), m.scale(g.z, d.z))), k);
        }
    }.of;
    // Frames point z forward, so their handedness is the mirror of a mesh's.
    r.part(unit, f.at(at), turn(f, x, long), turn(f, y, long), turn(f, m.cross(y, x), long), c);
}

const Mood = enum { calm, glad, low };

/// A blade laid along a line. The back is the side the tip curls toward.
fn blade(r: *gfx.Renderer, f: Frame, mesh: gfx.Unit, base: m.Vec3, tip: m.Vec3, back: m.Vec3, width: f32, depth: f32, color: rl.Color) void {
    const y = m.sub(f.at(tip), f.at(base));
    const x = m.norm(m.cross(y, m.sub(f.at(back), f.o)));
    const z = m.norm(m.cross(x, y));
    const size = m.len(f.y);
    r.part(mesh, f.at(base), m.scale(x, width * size), y, m.scale(z, depth * size), color);
}

// The same pressed sprig appears on both coats and the club bag.
fn sprig(r: *gfx.Renderer, f: Frame) void {
    f.span(r, .tube, v3(-0.029, -0.051, 0), v3(0.024, 0.030, 0), 0.005, brass);
    for ([_]m.Vec3{ v3(-0.042, 0.032, 0), v3(0.040, 0.067, 0), v3(0.057, -0.005, 0) }) |p|
        blade(r, f, .leaf, v3(-0.015, -0.023, 0), p, v3(0, 0, 1), 0.016, 0.009, brass);
}

fn coat(r: *gfx.Renderer, f: Frame, hem: [4]f32) void {
    r.setHem(hem);
    f.solid(r, .coat, m.zero3, v3(1, 1, 1), rl.Color.white);
    r.setHem(.{ 0, 0, 0, 0 });
    const pin = f.turned(v3(-0.079, 0.455, 0.234), -0.28, 0);
    pin.solid(r, .ball, m.zero3, v3(0.073, 0.073, 0.025), binding);
    pin.solid(r, .ring, v3(0, 0, 0.009), v3(0.065, 0.065, 0.045), hex(0xc58650));
    sprig(r, pin.turned(v3(0, 0, 0.025), 0, 0));
}

fn hold(t: f32, start: f32, arrive: f32, leave: f32, end: f32) f32 {
    return m.smoothstep(start, arrive, t) - m.smoothstep(leave, end, t);
}

const strap_grip = cloth.strap_grip;

fn strap(r: *gfx.Renderer, torso: Frame) void {
    torso.solid(r, .strap, m.zero3, v3(1, 1, 1), rl.Color.white);
}

pub const Rig = struct {
    base: Frame,
    body: Frame,
    torso: Frame,
    head: Frame,
    pose: Pose,
    hips: m.Vec3,
    legs: [2]Leg,
    palms: [2]m.Vec3,
    elbows: [2]m.Vec3,
    stroke: ?Swing.Stroke,
    held: ?Held,
    held_in: usize,
    hem: [4]f32,
    mood: Mood,
    squint: f32,

    pub fn packFrame(a: *const Rig) ?Frame {
        if (a.pose == .stand) return a.base;
        if (a.pose != .walk) return null;
        const g = a.pose.walk;
        const phase = g.phase * std.math.tau;
        const sway = g.weight * @sin(phase - 0.35);
        const bob = -g.weight * (0.02 + 0.04 * @cos(2 * phase - 0.50));
        return a.base.turned(v3(-0.02 * sway, bob, 0), 0.12 * sway - 0.14 * g.turn, 0.12 * g.weight);
    }

    pub fn mount(a: *const Rig) drape.Mount {
        return .{
            .collar = a.torso.at(v3(-0.142, 0.49, -0.116)),
            .right = a.torso.x,
            .back = m.scale(a.torso.z, -1),
            .head = a.head.o,
            .shoulders = a.torso.at(shoulderAt(0)),
            .elbow = a.elbows[0],
            .waist = a.torso.at(v3(0, -0.06, 0)),
            .bottom = a.base.o.y,
            .bag = if (a.packFrame()) |p| Kit.collider(packAt(p)) else null,
            .hem = a.hem,
            .wake = if (a.pose == .swing) a.pose.swing.s.flutter else 0,
        };
    }
};

pub fn rig(f: Frame, pose: Pose) Rig {
    var hips = v3(0, 0.70, 0);
    var legs = [2]Leg{ Leg.rest(-1), Leg.rest(1) };
    var hands = [2]m.Vec3{ v3(-0.37, 0.66, 0.06), v3(0.37, 0.66, 0.06) };
    var twist: f32 = 0;
    var bow: f32 = 0;
    var look_yaw: f32 = 0;
    var nod: f32 = 0;
    var tilt: f32 = 0;
    var cover: f32 = 0;
    var stroke: ?Swing.Stroke = null;
    var squint: f32 = 0;
    var held: ?Held = null;
    var held_in: usize = 1;
    var body = f;
    var hem = [4]f32{ 0, 0, 0, 0 };
    var mood = Mood.calm;
    switch (pose) {
        .stand, .walk => {
            const g: Gait = if (pose == .stand) .{ .time = pose.stand } else pose.walk;
            const phase = g.phase * std.math.tau;
            const weight = g.weight;
            const idle = 1 - weight;
            const run = weight * g.pace;
            const breath = @sin(g.time * 2.1) * idle;
            const glance = @mod(g.time, 13.0);
            const scan = hold(glance, 2.1, 2.8, 5.0, 6.1);
            const return_glance = hold(glance, 7.7, 8.8, 10.6, 11.5);
            hands[0].y += 0.014 * breath - 0.042 * idle;
            hands[0].z += 0.022 * breath;
            bow = 0.058 * idle - 0.011 * breath;
            nod = (0.064 + 0.025 * @sin(g.time * 1.05 - 0.3) - 0.10 * scan) * idle;
            look_yaw = (0.39 * scan - 0.23 * return_glance) * idle;
            tilt = (-0.066 + 0.078 * return_glance) * idle;
            for (&legs, 0..) |*leg, i| leg.* = g.step(i);
            const pump = @sin(phase - 0.18);
            hands[0].z += (0.21 * weight + 0.11 * run) * pump + 0.10 * run;
            hands[0].y += 0.08 * weight + 0.12 * run * (1 + pump);
            hips = m.add(hips, g.load());
            const sway = @sin(phase - 0.20);
            const flare = weight * sway * sway;
            hem = .{
                0.022 * weight * sway,
                -0.042 * weight - 0.027 * run - 0.025 * flare,
                0.04 * weight,
                0.105 * weight + 0.060 * run + 0.030 * flare,
            };
            bow += 0.08 * weight + 0.13 * run;
            twist = -1.3 * hips.x * idle + (0.12 * weight + 0.09 * run) * @sin(phase);
            nod += 0.07 * run + 0.03 * weight * @sin(phase * 2) - g.gaze;
            look_yaw = look_yaw * (1 - g.listening) + 0.36 * g.turn;
            tilt += 0.046 * weight * @cos(phase - 0.36) + 0.10 * g.turn;
            nod += g.listening * (0.04 * @sin(g.time * 1.86) - 0.062);
            hem[0] -= 0.041 * g.turn;
            squint = 0.22 * run;
        },
        .swing => |s| {
            const putting = s.club == .putter;
            const shot = s.s.stroke(s.club);
            stroke = shot;
            held = .{ .grip = shot.grip, .line = shot.line, .normal = shot.normal, .club = s.club };
            legs = Leg.address(putting);
            const lift = s.s.flutter;
            hem = .{ 0.024 * shot.follow + 0.032 * lift, -0.018 + 0.09 * shot.follow * shot.follow, 0.032 + 0.08 * lift, 0.045 + 0.062 * lift };
            hips = shot.hips;
            twist = shot.twist;
            bow = shot.bow;
            nod = shot.nod;
            look_yaw = m.lerp(-0.30 * twist, if (putting) -1.04 else -1.35, s.s.watch);
            squint = 0.18 * s.s.load + 0.08 * s.s.watch;
            tilt = -0.11 * lift + 0.095 * shot.follow;
        },
        .heed => |h| {
            const a = h.act();
            const rest = (Gait{ .time = h.time }).load();
            hips = m.add(hips, m.add(rest, a.hips));
            hands = if (a.lefty) .{ a.grip, a.free } else .{ a.free, a.grip };
            held_in = if (a.lefty) 0 else 1;
            held = a.inHand(h.club);
            bow = a.bow;
            nod = a.nod;
            look_yaw = a.yaw;
            tilt = a.tilt;
            squint = a.squint;
            mood = h.mood();
        },
        .holed => |h| {
            const t = h.t;
            if (h.over_par <= -2) {
                // Two leaps, then the realization that Odette is watching.
                const jump = leap(t);
                const air = jump.air;
                const fists = hold(t, 0.05, 0.29, 2.05, 2.55);
                const caught = m.smoothstep(1.55, 1.85, t);
                hips.y -= 0.112 * jump.bend;
                bow = 0.19 * jump.bend - 0.063 * air;
                twist = 0.10 * air - 0.17 * caught;
                body.o = m.mad(body.o, body.y, jump.height);
                for (&legs, 0..) |*leg, i| {
                    const tuck: f32 = if (i == 1) 1 else 0.5;
                    leg.foot = m.add(leg.foot, v3(0, 0.12 * air * tuck, -0.17 * air * tuck));
                    leg.roll = 0.69 * air * tuck;
                }
                for (&hands) |*hand| {
                    const reach = 1.56 - 0.16 * jump.bend + 0.12 * hand.x - 0.13 * caught;
                    hand.* = m.mix(hand.*, v3(1.17 * hand.x, reach, 0.12), fists);
                }
                nod = -0.24 * fists * (1 - caught) + 0.20 * jump.bend + 0.30 * hold(t, 3.0, 3.25, 3.3, 3.6);
                look_yaw = 0.95 * hold(t, 1.55, 1.8, 2.9, 3.3);
                tilt = 0.10 * caught * fists;
                hem = .{ 0, 0.05 * air, 0.05 * air, 0.09 * air };
                mood = .glad;
            } else if (h.over_par == -1) {
                const rise = hold(t, 0.12, 0.46, 1.6, 2.3);
                const pull = hold(t, 0.43, 0.69, 1.5, 2.3);
                const dip = hold(t, 0, 0.14, 0.14, 0.40);
                hips.x = 0.05 * rise;
                hips.y += 0.020 * rise - 0.055 * dip;
                twist = -0.24 * rise + 0.12 * pull;
                hands[1] = v3(0.37 + 0.17 * rise - 0.08 * pull, 0.66 + 0.79 * rise - 0.28 * pull, 0.06 + 0.16 * rise);
                hands[0].z -= 0.13 * rise;
                nod = 0.22 * dip - 0.13 * rise + 0.21 * hold(t, 0.59, 0.91, 0.91, 1.35);
                tilt = -0.12 * rise + 0.055 * pull;
                mood = .glad;
            } else if (h.over_par == 0) {
                // Straightens the scarf as if par had been the plan.
                const tug = hold(t, 0.35, 0.70, 1.6, 2.1);
                hands[1] = m.mix(hands[1], v3(0.09, 1.12, 0.31), tug);
                hands[1].y -= 0.05 * hold(t, 0.85, 1.0, 1.1, 1.25);
                bow = -0.07 * tug;
                nod = -0.16 * tug + 0.36 * hold(t, 2.0, 2.2, 2.25, 2.6);
                look_yaw = 0.55 * hold(t, 1.7, 2.0, 2.9, 3.4);
            } else if (h.over_par == 1) {
                const sigh = m.smoothstep(0.16, 0.89, t) - 0.48 * m.smoothstep(1.6, 2.9, t);
                hips.y -= 0.04 * sigh;
                for (&hands) |*hand| hand.* = m.add(hand.*, v3(-hand.x * 0.18 * sigh, -0.10 * sigh, 0.15 * sigh));
                bow = 0.28 * sigh;
                nod = 0.12 + 0.37 * sigh;
                look_yaw = 0.16 * @sin(4 * t) * sigh;
                tilt = 0.155 * sigh;
                mood = .low;
            } else {
                const sink = hold(t, 0.39, 0.99, 1.78, 2.66);
                const weight = hold(t, 0.30, 0.91, 2.91, 3.95);
                const glance = hold(t, 1.96, 2.50, 2.93, 3.54);
                const breath = hold(t, 0.14, 0.51, 0.58, 1.00);
                cover = hold(t, 0.53, 0.99, 1.79, 2.40);
                hips.x -= 0.078 * weight;
                hips.y += 0.012 * breath - 0.10 * sink - 0.024 * weight;
                hips.z -= 0.017 * sink;
                twist = -0.16 * sink + 0.18 * glance;
                bow = 0.33 * sink - 0.057 * breath + 0.09 * weight;
                nod = 0.11 - 0.19 * breath + 0.67 * hold(t, 0.59, 1.15, 1.83, 2.37) - 0.47 * glance + 0.20 * hold(t, 3.08, 3.46, 3.50, 4.20);
                look_yaw = -0.16 * sink + 1.18 * glance;
                tilt = -0.19 * sink + 0.089 * glance;
                squint = 0.94 * hold(t, 0.48, 0.87, 1.85, 2.15);
                hands[1] = m.mix(hands[1], v3(0.179, 0.744, 0.110), weight);
                hem = .{ 0.087 * weight, -0.155 * sink, 0.085 * sink, 0.168 * sink };
                mood = .low;
            }
        },
    }
    const torso = body.turned(hips, twist, bow);
    var head = body.turned(m.zero3, twist * 0.25 * (1 - @min(1, @abs(look_yaw))) + look_yaw, nod);
    head.o = hoodAt(body, torso, nod);
    head = head.tilted(tilt);
    if (stroke) |shot| hands = .{ shot.palm(-1), shot.palm(1) };
    const arm = arm_segment * m.len(body.y);
    var elbows: [2]m.Vec3 = undefined;
    var palms: [2]m.Vec3 = undefined;
    for (hands, 0..) |hand, i| {
        const side: f32 = if (i == 0) -1 else 1;
        const shoulder = torso.at(shoulderAt(side));
        palms[i] = if ((pose == .stand or pose == .walk) and i == 1) torso.at(strap_grip) else body.at(hand);
        if (cover > 0 and i == 0) {
            const rub = hold(pose.holed.t, 1.06, 1.41, 1.48, 1.86);
            const brow = head.at(v3(-0.068 + 0.047 * rub, 0.015 - 0.024 * rub, cloth.face_depth + 0.101));
            const arc = m.scale(body.z, 0.51 * cover * (1 - cover));
            palms[i] = m.add(m.mix(palms[i], brow, cover), arc);
        }
        const down_hint = if (pose == .walk and i == 0) -0.9 + 0.5 * pose.walk.weight else -0.9;
        const reach_back = if (stroke != null) 0.4 else if (i == 1) -0.6 + 0.19 * cover else -0.6;
        const hint = m.add(m.scale(torso.x, side * 0.8), m.add(m.scale(body.y, down_hint), m.scale(torso.z, reach_back)));
        elbows[i] = m.elbow(shoulder, palms[i], arm, arm, m.norm(hint));
    }
    return .{
        .base = f,
        .body = body,
        .torso = torso,
        .head = head,
        .pose = pose,
        .hips = hips,
        .legs = legs,
        .palms = palms,
        .elbows = elbows,
        .stroke = stroke,
        .held = held,
        .held_in = held_in,
        .hem = hem,
        .mood = mood,
        .squint = squint,
    };
}

fn bendAxis(start: m.Vec3, joint: m.Vec3, end: m.Vec3) m.Vec3 {
    return m.norm(m.cross(m.sub(end, joint), m.sub(joint, start)));
}

test "sleeves keep the same fold on the outside of each elbow through the stroke" {
    const base = Frame.standing(m.zero3, m.heading(1.2), 1);
    for ([_]swing.Club{ .w1, .i5, .putter }) |club| {
        var previous: [2]m.Vec3 = undefined;
        const amount = Swing.windUp(club == .putter, 1);
        for (0..361) |frame| {
            const t = @as(f32, @floatFromInt(frame)) / 120;
            const stroke = if (t < 1) Swing.back(amount * t) else Swing.through(amount, t - 1);
            const a = rig(base, .{ .swing = .{ .s = stroke, .club = club } });
            for (a.palms, a.elbows, [_]f32{ -1, 1 }, &previous) |palm, elbow, side, *last| {
                const shoulder = a.torso.at(shoulderAt(side));
                const axis = bendAxis(shoulder, elbow, palm);
                if (frame > 0) try std.testing.expect(m.dot(axis, last.*) > 0);
                last.* = axis;
            }
        }
    }
}

fn fitted(r: *gfx.Renderer, unit: gfx.Unit, start: m.Vec3, end: m.Vec3, hinge: m.Vec3, size: f32) void {
    const along = m.sub(end, start);
    if (m.dot(hinge, hinge) == 0) return r.span(unit, start, end, size, rl.Color.white);
    const x = m.scale(hinge, size);
    const z = m.scale(m.norm(m.cross(x, along)), size);
    r.part(unit, start, x, along, z, rl.Color.white);
}

pub fn drawGolfer(r: *gfx.Renderer, a: *const Rig, fabric: *const drape.Fabric, g: *const Ground) void {
    if (!a.base.visible(r)) return;
    const size = m.len(a.base.y);
    const body = a.body;
    const torso = a.torso;
    const pose = a.pose;
    const stroke = a.stroke;
    const carrying = pose == .stand or pose == .walk;
    for (a.legs, 0..) |leg, i| {
        const side: f32 = if (i == 0) -1 else 1;
        const boot = if (stroke) |shot|
            leg.planted(body, g, if (i == 1) shot.follow else 0)
        else if (pose == .holed)
            leg.boot(body)
        else
            leg.walking(body, g);
        const ankle = boot.at(Leg.ankle);
        const hip = leg.hipAt(body, a.hips, ankle);
        const turn = if (stroke) |shot| shot.follow else 0;
        const knee_axis = m.mix(body.z, m.scale(body.x, -1), turn);
        const knee = m.elbow(hip, ankle, Leg.thigh * size, Leg.shin * size, knee_axis);
        fitted(r, .gaiter, ankle, knee, bendAxis(ankle, knee, hip), size);
        r.span(.tube, knee, hip, 0.061 * size, night);
        boot.solid(r, .boot, m.zero3, v3(1, 1, 1), rl.Color.white);
        boot.solid(r, .block, v3(side * 0.084, 0.140, 0.032), v3(0.013, 0.016, 0.022), brass);
    }

    var hem = fabric.hem;
    hem[3] = @max(hem[3], a.hem[3]);
    coat(r, torso, hem);
    const attach = a.mount();
    r.scarf(&fabric.edges(attach, 0), mustard);
    r.scarf(&fabric.edges(attach, 1), hex(0xb35c30));
    if (carrying) strap(r, torso);

    if (a.held) |h| h.draw(r, body);
    for (a.palms, a.elbows, 0..) |palm, joint, i| {
        const side: f32 = if (i == 0) -1 else 1;
        const shoulder = torso.at(shoulderAt(side));
        const hinge = bendAxis(shoulder, joint, palm);
        fitted(r, .upper_sleeve, shoulder, joint, hinge, size);
        fitted(r, .sleeve, joint, palm, hinge, size);
        const on_strap = carrying and i == 1;
        const closed = if (stroke != null or i == a.held_in) a.held else null;
        const axis = if (on_strap)
            m.sub(torso.at(cloth.strap_axis), torso.o)
        else if (closed) |h| m.sub(body.at(h.line), body.o) else m.scale(m.norm(m.sub(palm, joint)), size);
        const front = if (on_strap)
            m.scale(m.norm(m.cross(m.cross(axis, torso.z), axis)), size)
        else if (closed) |h| m.sub(body.at(h.normal), body.o) else m.scale(m.norm(m.cross(body.x, axis)), size);
        const thumb = m.add(m.scale(front, @cos(0.40)), m.scale(m.cross(axis, front), -side * @sin(0.40) / size));
        const relaxed = !on_strap and closed == null and switch (pose) {
            .stand, .walk => true,
            .heed => |h| h.stance != .sink,
            .holed => |h| h.over_par > 0 or (h.over_par >= -1 and i == 0),
            .swing => false,
        };
        const glove: gfx.Unit = if (!relaxed) .glove else if (i == 0) .left_glove else .right_glove;
        r.part(glove, palm, m.scale(m.cross(axis, thumb), 1 / size), axis, thumb, rl.Color.white);
    }

    hood(r, a.head, a.mood, a.squint);
}

fn leap(t: f32) struct { air: f32, height: f32, bend: f32 } {
    const takeoff: f32 = if (t < 0.87) 0.17 else 0.87;
    const duration: f32 = if (t < 0.87) 0.55 else 0.44;
    const u = m.clamp((t - takeoff) / duration, 0, 1);
    const air = 4 * u * (1 - u);
    const bend = hold(t, 0, 0.095, 0.095, 0.17) + hold(t, 0.72, 0.79, 0.79, 0.87) + 0.82 * hold(t, 1.31, 1.40, 1.40, 1.62);
    return .{ .air = air, .height = gravity * duration * duration * air / 8, .bend = bend };
}

/// A club in hand, in the frame of the body holding it.
const Held = struct {
    grip: m.Vec3,
    line: m.Vec3,
    normal: m.Vec3,
    club: swing.Club,

    fn draw(h: Held, r: *gfx.Renderer, body: Frame) void {
        const tip = clubTip(h.grip, h.line);
        body.span(r, .tube, m.mad(h.grip, h.line, -0.14), m.mad(h.grip, h.line, 0.20), 0.028, night);
        body.span(r, .tube, h.grip, tip, 0.017, hex(0xb8946c));
        const x = m.cross(h.normal, h.line);
        const y = m.add(m.scale(h.normal, down.z), m.scale(h.line, down.y));
        const head = Frame{
            .o = body.at(tip),
            .x = m.sub(body.at(x), body.o),
            .y = m.sub(body.at(y), body.o),
            .z = m.sub(body.at(m.cross(x, y)), body.o),
        };
        body.span(r, .tube, m.mad(tip, h.line, -0.095), tip, 0.021, binding);
        body.span(r, .tube, m.mad(tip, h.line, -0.105), m.mad(tip, h.line, -0.084), 0.022, brass);
        clubFace(r, head, h.club);
    }
};

/// A short closing stroke and a lazier return. The expression is still
/// drawn on the closed lid, so a blink never extinguishes the eyes.
fn eyelid(t: f32, period: f32) f32 {
    const u = @mod(t + 0.62, period);
    return 1 - m.smoothstep(0, 0.060, u) * m.smoothstep(0.190, 0.075, u);
}

fn hood(r: *gfx.Renderer, f: Frame, mood: Mood, squint: f32) void {
    r.part(.hood, f.o, m.scale(f.x, -1), m.scale(f.z, -1), f.y, rl.Color.white);
    const aperture = eyelid(r.time, 3.9) * (1 - squint * 0.65);
    for ([_]f32{ -1, 1 }) |s| {
        const eye = f.turned(v3(s * 0.075, -0.036, cloth.face_depth + 0.002), 0, 0);
        const slope: f32 = switch (mood) {
            .calm => 0.009,
            .low => -0.020,
            .glad => 0.012,
        };
        const wide: f32 = switch (mood) {
            .calm => 0.017,
            .low => 0.012,
            .glad => 0.020,
        };
        const inner = v3(-s * 0.049, -slope, -0.001);
        const outer = v3(s * 0.061, slope, -0.001);
        blade(r, eye, .leaf, inner, outer, v3(0, 0, 1), m.lerp(0.005, wide, aperture), 0.004, pale);
    }
    for ([_]f32{ -1, 1 }) |side| {
        const origin = v3(side * 0.145, 0.217, 0.073 * side);
        const out = v3(side * 0.68, 0.92, 0.22 * side);
        const length: f32 = if (side > 0) 0.47 else 0.415;
        curl(r, f, if (side > 0) .horn else .stub, origin, out, v3(-side * 0.5, 1, 0), length, rl.Color.white);
    }
}

const MemberPose = struct {
    body: Frame,
    chest: Frame,
    prop: Frame,
    head: Frame,
    width: f32,
    height: f32,
    hare: bool,
    framing: f32,
    shutter: f32,

    const finder = v3(0, 0.149, -0.110);
    const cane_tip = v3(0.026, -0.912, 0.139);
    const ferrule = 0.024;

    fn faceScale(p: MemberPose) f32 {
        return if (p.hare) 0.764 else 1;
    }

    fn eye(p: MemberPose, side: f32) Frame {
        const span = p.faceScale();
        return p.head.turned(v3(side * 0.188 * span, 0.039, 0.207 * span), side * 0.902, -0.19).tilted(-side * 0.09);
    }

    fn nose(p: MemberPose) m.Vec3 {
        return v3(0, -0.036, 0.396 * p.faceScale());
    }

    fn shutterButton(p: MemberPose) m.Vec3 {
        return v3(0.134, 0.150 - 0.018 * p.shutter, 0.016);
    }

    fn shoulder(p: MemberPose, s: f32) m.Vec3 {
        return p.chest.at(v3(s * p.width * 0.811, -0.167, 0));
    }

    fn hand(p: MemberPose, s: f32) Frame {
        if (p.hare) return if (s > 0)
            p.prop.turned(v3(0.202, 0.034, 0.003), -0.45, -0.14).tilted(0.23)
        else
            p.prop.turned(v3(-0.154, -0.093, 0.082), -0.62, -0.16).tilted(1.56);
        return if (s > 0)
            p.prop.turned(v3(0.062, 0.062, -0.005), 1.22, -0.32).tilted(-1.81)
        else
            p.prop.turned(v3(-0.053, -0.092, 0.047), 1.71, 1.52);
    }

    fn elbow(p: MemberPose, s: f32) m.Vec3 {
        const hint = m.sub(m.scale(p.chest.x, 0.7 * s), p.chest.y);
        const size = m.len(p.chest.y);
        const upper: f32 = if (p.hare) 0.332 else 0.401;
        return m.elbow(p.shoulder(s), p.hand(s).o, upper * size, p.forearm(), hint);
    }

    fn forearm(p: MemberPose) f32 {
        return m.len(p.chest.y) * @as(f32, if (p.hare) 0.347 else 0.424);
    }
};

fn memberPose(base: Frame, speech: Speech, hare: bool) MemberPose {
    const t = speech.time;
    const beat = @mod(t, 14.5);
    const framing = if (hare) hold(beat, 6, 6.9, 8.24, 9.1) * m.smoothstep(0.6, 0, speech.focus) else 0;
    const pair = hold(beat, 7.28, 7.39, 7.48, 7.67) + hold(beat, 7.81, 7.92, 8.01, 8.20);
    const shutter = m.smoothstep(0.97, 1, framing) * pair;
    const reframe = framing * hold(beat, 7.51, 7.79, 8.24, 8.9);
    const breathe_out = if (hare) 0 else hold(beat, 1.8, 3.6, 5.4, 7.2) * (1 - speech.focus);
    const breath = @sin(t * @as(f32, if (hare) 1.8 else 1.39)) * (1 - 0.89 * framing);
    const turn = speech.pivot();
    const rest = speech.look();
    const planted = base.turned(m.zero3, turn, 0);
    const width: f32 = if (hare) 0.327 else 0.479;
    const hip: f32 = if (hare) 0.551 else 0.294;
    const tall: f32 = if (hare) 1.4 else 1.237;
    const stir = speech.bearing.stretch - 0.4 * speech.bearing.lid;
    const lean = @as(f32, if (hare) -0.025 else 0.083) + speech.focus * 0.045 - speech.withdraw * 0.081 - 0.036 * stir + 0.061 * breathe_out;
    const lift = 0.012 * breath + 0.034 * stir - 0.10 * speech.nod - 0.037 * breathe_out;
    const twist = if (hare) 0.33 * rest + 0.22 * framing else m.clamp(0.23 * rest, -0.27, 0.27);
    const weight = speech.footfall(-1).lift - speech.footfall(1).lift;
    const brace = if (hare) -0.025 - 0.044 * framing else 0.036 + 0.029 * breathe_out;
    const body = planted.turned(v3(brace + weight * 0.47, hip + lift - 0.18 * @abs(weight), 0), twist, lean).tilted(if (hare) 0.042 else -0.036);
    const chest = body.turned(v3(0, tall - hip, 0), 0, 0);
    const nod = speech.nod + 0.034 * @sin(t * 1.38) - 0.08 * speech.bearing.chin;
    const pitch = if (hare) 0.29 - speech.focus * 0.21 + speech.withdraw * 0.13 else 0.053 - speech.focus * 0.11 + 0.13 * breathe_out;
    const watch = m.lerp(0.98 * rest - twist, 0.033, framing) + 0.052 * reframe - 0.20 * breathe_out;
    const dip = m.lerp(pitch + nod - lean, -0.044, m.smoothstep(0.02, 0.82, framing));
    const head = chest.turned(v3(0, 0.269, if (hare) 0.068 else 0.094), watch, dip).tilted(0.032 * breath + 0.065 * speech.focus - 0.09 * framing);
    const raise = 0.082 * speech.focus + 0.062 * speech.bearing.stretch;
    const rise = 0.28 * speech.step * (1 - speech.step) * @min(1, @abs(speech.pivot_angle - speech.planted_yaw));
    var pose = MemberPose{
        .body = body,
        .chest = chest,
        .prop = planted.turned(v3(0.070, MemberPose.ferrule - MemberPose.cane_tip.y + rise, 0.504), -0.25, 0),
        .head = head,
        .width = width,
        .height = tall - hip,
        .hare = hare,
        .framing = framing,
        .shutter = shutter,
    };
    if (hare) {
        const eye = pose.eye(-1);
        pose.prop = chest.turned(
            v3(0, -0.441 + raise, 0.361 + 0.36 * framing),
            0.18 * (speech.plume_turn - speech.turn) * (1 - framing) + 0.052 * reframe,
            m.lerp(0.27 - 2.6 * raise, -0.014, framing) - 0.021 * reframe,
        ).tilted((-0.093 + 0.071 * speech.focus) * (1 - framing));
        const target = m.mad(eye.o, pose.prop.z, 0.175);
        pose.prop.o = m.mad(pose.prop.o, m.sub(target, pose.prop.at(MemberPose.finder)), framing);
    }
    return pose;
}

fn checkCameraPose(p: MemberPose) !void {
    const offset = m.sub(p.head.at(p.nose()), p.prop.o);
    const y = m.dot(p.prop.y, offset);
    const z = m.dot(p.prop.z, offset);
    try std.testing.expect(y > 0.16 or z < -0.14);
    for ([_]f32{ -1, 1 }) |s| try std.testing.expectApproxEqAbs(p.forearm(), m.len(m.sub(p.hand(s).o, p.elbow(s))), 1e-4);
}

test "Nell can lower her camera to greet a visitor throughout the shutter cycle" {
    const base = Frame.standing(m.zero3, m.heading(-2.57), 1);
    const dt = 1.0 / 60.0;
    for ([_]f32{ -2.7, -1.2, 0, 1.2, 2.7 }) |angle| {
        for (0..30) |i| {
            var speech = Speech{ .time = 6 + @as(f32, @floatFromInt(i)) * 0.1 };
            for (0..50) |_| {
                speech.time += dt;
                speech.focus = m.lerp(speech.focus, 1, m.ease(5, dt));
                speech.face(angle, dt);
                speech.feel(.plain, dt);
                try checkCameraPose(memberPose(base, speech, true));
            }
        }
    }
}

test "Nell takes two photos with her eye on the finder and both hands on the camera" {
    const base = Frame.standing(m.zero3, m.heading(-2.57), 1);
    var presses: usize = 0;
    var pressed = false;
    for (0..900) |i| {
        const p = memberPose(base, .{ .time = @as(f32, @floatFromInt(i)) / 60.0 }, true);
        if (p.shutter > 0) {
            const to_finder = m.sub(p.prop.at(MemberPose.finder), p.eye(-1).o);
            try std.testing.expect(m.dot(to_finder, p.prop.z) > 0);
            try std.testing.expect(m.len(m.cross(to_finder, p.prop.z)) < 1e-4);
            if (!pressed) presses += 1;
        }
        pressed = p.shutter > 0;
        try checkCameraPose(p);
    }
    try std.testing.expectEqual(@as(usize, 2), presses);
}

test "both members keep their grip while turning, breathing and addressing the golfer" {
    const base = Frame.standing(m.zero3, m.heading(2.6), 1);
    for ([_]bool{ false, true }) |hare| for ([_]f32{ -2.7, -1.18, 0, 1.18, 2.7 }) |turn| {
        var speech = Speech{};
        for (0..128) |i| {
            const dt = 1.0 / 60.0;
            const talking = i < 90;
            speech.time += dt;
            speech.focus = if (talking) 1 else 0;
            speech.withdraw = if (i < 48) 1 else 0;
            speech.nod = 0.1 * @sin(speech.time * 6);
            speech.face(if (talking) turn else 0, dt);
            speech.feel(if (talking) .startled else .plain, dt);
            const p = memberPose(base, speech, hare);
            if (!hare) {
                const height = p.prop.at(MemberPose.cane_tip).y - MemberPose.ferrule;
                if (speech.step == 0) try std.testing.expectApproxEqAbs(base.o.y, height, 1e-5) else try std.testing.expect(height >= base.o.y);
            }
            for ([_]f32{ -1, 1 }) |s| try std.testing.expectApproxEqAbs(p.forearm(), m.len(m.sub(p.hand(s).o, p.elbow(s))), 1e-4);
        }
    };
}

fn member(r: *gfx.Renderer, base: Frame, speech: Speech, hare: bool) void {
    const pose = memberPose(base, speech, hare);
    const body = pose.body;
    const chest = pose.chest;
    const width = pose.width;
    const jacket = if (hare) cloth.pine else cloth.tweed;
    const trim = hex(if (hare) 0x263842 else 0x633239);
    const size = m.len(base.y);
    for ([_]f32{ -1, 1 }) |s| {
        const step = speech.footfall(s);
        const shoe = base.turned(m.zero3, step.yaw, 0).turned(v3(s * width * 0.46, cloth.sole_height + step.lift, s * 0.074), s * 0.27, 0);
        shoe.solid(r, .boot, m.zero3, v3(1.17, 1, 1.28), rl.Color.white);
        r.span(.taper, body.at(v3(s * width * 0.38, 0.17, 0)), shoe.at(v3(0, 0.07, 0)), 0.136 * size, trim);
    }
    body.solid(r, if (hare) .pea_coat else .greatcoat, m.zero3, v3(width, pose.height, width), rl.Color.white);
    const pin = chest.turned(v3(-0.28 * width, -0.022, 0.792 * width), -0.29, 0);
    pin.solid(r, .ball, m.zero3, v3(0.063, 0.067, 0.025), trim);
    sprig(r, pin.turned(v3(0, 0, 0.022), 0, 0));
    for ([_]f32{ -1, 1 }) |s| {
        for ([_]f32{ 0.15, 0.33, 0.51 }) |u| {
            const x = 0.25 + 0.27 * u;
            const button = body.turned(v3(x * s * width, u * pose.height, width * (0.707 - 0.144 * u)), 0.30 * s, 0);
            button.solid(r, .ball, m.zero3, v3(0.024, 0.024, 0.016), brass);
        }
        blade(r, chest, .leaf, v3(s * width * 0.68, -0.05, width * 0.43), v3(s * 0.036, -0.408, width * 0.763), v3(0, 0, 1), 0.085, 0.037, trim);
        body.span(r, .taper, v3(s * 0.78 * width, 0.31, 0.405 * width), v3(s * 0.51 * width, 0.16, 0.61 * width), 0.026, trim);
    }
    if (hare) cameraInHand(r, pose) else walkingStick(r, pose.prop);
    for ([_]f32{ -1, 1 }) |s| {
        const shoulder = pose.shoulder(s);
        const hand = pose.hand(s);
        const elbow = pose.elbow(s);
        const radius = size * @as(f32, if (hare) 0.123 else 0.151);
        r.ball(shoulder, radius, jacket);
        r.span(.taper, shoulder, elbow, radius, jacket);
        r.span(.cuff, elbow, hand.o, radius * 0.86, jacket);
        r.span(.tube, m.mix(elbow, hand.o, 0.73), m.mix(elbow, hand.o, 0.775), radius * 0.744, trim);
        r.span(.taper, m.mix(elbow, hand.o, 0.80), hand.o, radius * 0.52, if (hare) leather else binding);
        if (hare and s > 0) {
            hand.solid(r, .glove, m.zero3, v3(1.12, 1.18, 1.03), rl.Color.white);
        } else {
            const glove: gfx.Unit = if (hare or s > 0) .right_glove else .left_glove;
            const scale = if (hare) v3(1.08, 1.15, 1.0) else v3(1.25, 1.20, 1.09);
            hand.solid(r, glove, m.zero3, scale, if (hare) rl.Color.white else hex(0xc68aad));
        }
    }
    memberHead(r, pose, speech);
}

fn cameraInHand(r: *gfx.Renderer, pose: MemberPose) void {
    const chest = pose.chest;
    const camera = pose.prop;
    const size = m.len(chest.y);
    const raised = pose.framing;
    for ([_]f32{ -1, 1 }) |s| {
        const lug = camera.at(v3(s * 0.168, 0.061, -0.059));
        const bend = chest.at(v3(s * 0.219 - raised * 0.056, -0.119 + 0.094 * raised, 0.189 + 0.095 * raised));
        r.span(.tube, chest.at(v3(s * 0.245, -0.034, 0.068)), bend, 0.018 * size, leather);
        r.span(.tube, bend, lug, 0.017 * size, leather);
        r.span(.tube, m.mix(bend, lug, 0.52), m.mix(bend, lug, 0.61), 0.022 * size, brass);
    }
    const enamel = hex(0x273341);
    camera.solid(r, .block, m.zero3, v3(0.177, 0.106, 0.089), night);
    camera.solid(r, .block, v3(0, 0.094, 0), v3(0.184, 0.023, 0.092), brass);
    camera.solid(r, .block, v3(0, -0.098, 0), v3(0.181, 0.013, 0.092), leather);
    const finder = MemberPose.finder;
    camera.solid(r, .block, m.add(finder, v3(0, -0.002, 0.089)), v3(0.061, 0.040, 0.089), enamel);
    camera.span(r, .tube, finder, m.add(finder, v3(0, 0, -0.049)), 0.033, leather);
    camera.span(r, .tube, m.add(finder, v3(0, 0, -0.043)), m.add(finder, v3(0, 0, -0.068)), 0.042, night);
    camera.solid(r, .block, m.add(finder, v3(0, 0, 0.179)), v3(0.038, 0.021, 0.002), hex(0x637883));
    camera.solid(r, .block, m.add(finder, v3(-0.026, 0, 0.182)), v3(0.009, 0.021, 0.002), cloth.fawn);
    camera.solid(r, .block, v3(0.121, 0.042, 0.092), v3(0.027, 0.016, 0.005), brass);
    camera.solid(r, .block, v3(0.121, 0.042, 0.098), v3(0.019, 0.009, 0.002), enamel);
    camera.span(r, .tube, v3(-0.116, 0.113, 0), v3(-0.116, 0.138, 0), 0.042, leather);
    camera.span(r, .tube, v3(-0.116, 0.135, 0), v3(-0.116, 0.145, 0), 0.036, enamel);
    const button = pose.shutterButton();
    camera.span(r, .tube, v3(button.x, 0.109, button.z), button, 0.023, night);
    const finger = m.add(button, v3(0, 0.017, 0));
    const joint = m.add(finger, v3(0.057, -0.009, 0.012));
    const hide = hex(0xb46a3e);
    camera.span(r, .taper, v3(0.222, 0.067, 0.016), joint, 0.042, hide);
    camera.span(r, .taper, joint, finger, 0.029, hide);
    camera.solid(r, .ball, finger, v3(0.022, 0.019, 0.022), hide);
    camera.solid(r, .ball, joint, v3(0.028, 0.026, 0.028), hide);
    camera.span(r, .tube, v3(0, 0, 0.08), v3(0, 0, 0.185), 0.089, enamel);
    camera.span(r, .tube, v3(0, 0, 0.107), v3(0, 0, 0.119), 0.093, brass);
    camera.span(r, .tube, v3(0, 0, 0.128), v3(0, 0, 0.169), 0.097, night);
    camera.solid(r, .ring, v3(0, 0, 0.181), v3(0.078, 0.078, 0.074), brass);
    camera.solid(r, .ball, v3(0, 0, 0.181), v3(0.062, 0.062, 0.018), hex(0x495872));
    camera.solid(r, .ball, v3(0, 0, 0.196), v3(0.036, 0.036, 0.009), night);
    blade(r, camera, .leaf, v3(-0.046, 0.011, 0.197), v3(0.004, 0.043, 0.197), v3(0, 0, 1), 0.010, 0.010, cloth.fawn);
}

fn walkingStick(r: *gfx.Renderer, grip: Frame) void {
    const tip = MemberPose.cane_tip;
    grip.span(r, .taper, m.zero3, tip, 0.033, leather);
    grip.solid(r, .ball, tip, v3(0.028, MemberPose.ferrule, 0.028), night);
    grip.span(r, .tube, tip, m.scale(tip, 0.93), 0.029, brass);
    grip.span(r, .tube, m.scale(tip, 0.122), m.scale(tip, 0.175), 0.036, brass);
    grip.span(r, .tube, v3(-0.082, 0, 0), v3(0.115, 0, 0), 0.041, leather);
    grip.span(r, .taper, v3(0.104, 0, 0), v3(0.144, -0.016, 0), 0.039, brass);
    grip.solid(r, .ball, v3(-0.079, 0, 0), v3(0.047, 0.055, 0.049), brass);
    grip.solid(r, .ball, v3(0.141, -0.014, 0), v3(0.025, 0.029, 0.029), brass);
}

fn memberHead(r: *gfx.Renderer, pose: MemberPose, speech: Speech) void {
    const hare = pose.hare;
    const head = pose.head;
    const t = speech.time;
    const span = pose.faceScale();
    r.part(if (hare) .hare else .badger, head.o, m.scale(head.x, span), m.scale(head.z, span), head.y, rl.Color.white);
    const blink = eyelid(t, if (hare) 3.4 else 4.3);
    const compose = m.smoothstep(0.65, 0.99, pose.framing);
    const lag = m.clamp(speech.turn - speech.plume_turn, -1, 1);
    for ([_]f32{ -1, 1 }) |s| {
        if (hare) {
            const beat = @mod(t, 14.5) - 0.11 * s;
            const twitch = pose.framing * (hold(beat, 7.44, 7.57, 7.63, 7.98) + 0.71 * hold(beat, 7.97, 8.10, 8.16, 8.51));
            const pitch = 0.062 * @sin(t * 1.41 + s) + speech.focus * 0.19 - 0.198 + 0.16 * speech.bearing.crest + (0.153 - 0.31 * speech.withdraw) * s - 0.15 * twitch;
            const ear = head.turned(v3(s * 0.091, 0.184, -0.063), 0.38 * s - 0.38 * lag - s * 0.27 * twitch, pitch).tilted(s * 0.26 + 0.15 - 0.27 * lag);
            ear.solid(r, .long_ear, m.zero3, v3(0.96, 1 + 0.071 * s, 1), rl.Color.white);
        } else {
            const ear = head.turned(v3(s * 0.255, 0.123, -0.069), s * 0.75, -0.21).tilted(s * 0.43);
            ear.solid(r, .ball, m.zero3, v3(0.073, 0.103, 0.048), cloth.fawn);
            ear.solid(r, .ball, v3(0, 0, 0.023), v3(0.057, 0.081, 0.034), cloth.mask);
        }
        const eye = pose.eye(s);
        const lid = m.lerp(blink * (1 - 0.43 * speech.bearing.lid), if (s < 0) 0.76 else 0, compose);
        blade(r, eye, .leaf, v3(-s * 0.059, 0, 0), v3(s * 0.076, 0, 0), v3(0, 0, 1), 0.009 + 0.021 * lid, 0.016, night);
        if (lid > 0.05) {
            blade(r, eye, .leaf, v3(-0.042, -0.002, 0.014), v3(0.042, -0.002, 0.014), v3(0, 0, 1), 0.017 * lid, 0.007, pale);
            const look = -s * (0.008 + 0.004 * speech.focus) + 0.011 * lag;
            eye.solid(r, .ball, v3(look, -0.002, 0.021), v3(0.011, 0.016 * lid, 0.004), night);
        }
        const lift = 0.052 + 0.021 * speech.bearing.stretch + 0.005 * s * speech.focus;
        const tail = 0.006 - 0.019 * speech.focus - 0.025 * speech.bearing.lid;
        blade(r, eye, .leaf, v3(-s * 0.042, lift, -0.004), v3(s * 0.086, lift + tail, -0.019), v3(0, 0, 1), 0.014, 0.015, if (hare) cloth.mask else cloth.fawn);
    }
    head.solid(r, .ball, pose.nose(), v3(0.067 * span, 0.039, 0.046 * span), night);
    const jaw = head.turned(v3(0, -0.108, 0.118 * span), 0, 0.211 * speech.jaw);
    jaw.solid(r, .ball, v3(0, -0.026, 0.107 * span), v3(0.114 * span, 0.044, 0.129 * span), cloth.fawn);
    jaw.solid(r, .ball, v3(0, -0.003, 0.152 * span), v3(0.092 * span, 0.013, 0.094 * span), cloth.mask);
    if (!hare) {
        const cap = head.turned(v3(0, 0.194, -0.017), -0.11, 0.068).tilted(-0.079);
        cap.solid(r, .flat_cap, m.zero3, v3(1, 1, 1), rl.Color.white);
        cap.solid(r, .ball, v3(0, 0.157, -0.07), v3(0.032, 0.017, 0.034), leather);
    }
}

const HeronFoot = struct {
    ankle: m.Vec3,
    toes: [3]struct { joint: m.Vec3, nail: m.Vec3 },
    spur: m.Vec3,

    fn place(g: *const Ground, p: m.Vec3, level: f32, support: f32) m.Vec3 {
        const turf = g.heightAt(p.x, p.z);
        return v3(p.x, @max(turf, p.y + support * (turf - level)), p.z);
    }

    fn pose(base: Frame, speech: Speech, side: f32, g: *const Ground) HeronFoot {
        const step = speech.footfall(side);
        const tuck = if (side > 0) m.smoothstep(0, 1, speech.bearing.perch) else 0;
        const reach = 0.063 * side + 0.13 * tuck * (1 - tuck) - 0.043 * tuck;
        const lift = step.lift + 0.439 * tuck;
        const ankle = v3(side * 0.093 - 0.042 * tuck, 0.028 + lift, reach);
        const f = base.turned(m.zero3, step.yaw, 0).turned(ankle, 0, 1.6 * step.lift + 1.33 * tuck);
        const support = m.smoothstep(0.23, 0, lift);
        var result: HeronFoot = undefined;
        result.ankle = place(g, f.o, base.o.y, support);
        result.spur = place(g, f.at(v3(0, -0.028, -0.078)), base.o.y, support);
        for (&result.toes, [_]f32{ -0.52, 0, 0.52 }) |*toe, angle| {
            const p = v3(0.132 * @sin(angle * (1 - 0.37 * tuck) + 0.16 * side), -0.015, 0.157 * @cos(angle));
            const q = v3(p.x * 1.26, -0.028 - 0.021 * tuck, p.z * (1.26 - 0.12 * tuck));
            toe.joint = place(g, f.at(p), base.o.y, support);
            toe.nail = place(g, f.at(q), base.o.y, support);
        }
        return result;
    }
};

test "Odette keeps each supporting claw on the slope as the other foot steps" {
    var g = try Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    for ([_]m.Vec3{ g.seat(48, -331), g.seat(51.3, -329.7) }) |pos| {
        for (0..12) |i| {
            const body = Frame.standing(pos, m.heading(m.radians(30 * @as(f32, @floatFromInt(i)))), Look.odette.size());
            var pose = Speech{ .bearing = .{ .perch = 1 } };
            for (0..60) |_| {
                pose.face(-2.75, 1.0 / 60.0);
                pose.feel(.plain, 1.0 / 60.0);
                for ([_]f32{ -1, 1 }) |s| {
                    const foot = HeronFoot.pose(body, pose, s, &g);
                    const planted = (s < 0 or pose.bearing.perch == 0) and pose.footfall(s).lift == 0;
                    for (foot.toes) |toe| {
                        const clearance = toe.nail.y - g.heightAt(toe.nail.x, toe.nail.z);
                        try std.testing.expect(if (planted) @abs(clearance) < 0.0001 else clearance >= 0);
                    }
                }
            }
        }
    }
}

fn odette(r: *gfx.Renderer, base: Frame, speech: Speech, g: *const Ground) void {
    const t = speech.time;
    const deep = cloth.quill;
    const straw = hex(0xb57b43);
    const settle = 0.072 * speech.step * (1 - speech.step) * @min(1, @abs(speech.pivot_angle - speech.planted_yaw));
    const mien = speech.bearing;
    const laugh = mien.shake * @sin(t * 15);
    const breath = 0.012 * @sin(t * 1.7) - settle + 0.012 * laugh;
    const drift = 0.016 * @sin(t * 1.13);
    const wake = m.clamp(speech.turn - speech.plume_turn, -1, 1);
    const yaw = speech.pivot();
    const turn = speech.look();
    const f = base.turned(m.zero3, yaw, 0);
    const shift = 0.024 * @sin(t * 0.62) + 0.026 * speech.focus + 0.39 * (speech.footfall(-1).lift - speech.footfall(1).lift) - 0.080 * mien.perch;
    const lean = 0.079 * speech.withdraw + 0.025 * mien.stretch + 0.021 * mien.chin;
    const torso = f.turned(v3(shift, breath, 0), speech.shoulders() - yaw, -lean);
    const size = m.len(f.y);
    for ([_]f32{ -1, 1 }) |s| {
        const planted = HeronFoot.pose(base, speech, s, g);
        const foot = planted.ankle;
        const upper = 0.340 - 0.020 * s;
        const lower = 0.347 + 0.020 * s;
        const thigh = Leg.socketAt(torso.at(v3(s * 0.084, 0.689, 0.014)), foot, upper + lower, size);
        const hock = m.elbow(thigh, foot, upper * size, lower * size, m.scale(f.z, -1));
        r.span(.taper, hock, foot, 0.026 * size, straw);
        r.ball(hock, 0.034 * size, straw);
        r.span(.taper, thigh, hock, 0.041 * size, straw);
        if (s < 0) {
            r.span(.tube, m.mix(foot, hock, 0.43), m.mix(foot, hock, 0.64), 0.030 * size, deep);
            r.span(.tube, m.mix(foot, hock, 0.54), m.mix(foot, hock, 0.58), 0.031 * size, brass);
        }
        for (planted.toes) |toe| {
            r.span(.taper, foot, toe.joint, 0.021 * size, straw);
            r.span(.cone, m.mix(foot, toe.joint, 0.97), toe.nail, 0.014 * size, binding);
        }
        r.span(.cone, foot, planted.spur, 0.019 * size, straw);
    }
    torso.solid(r, .breast, m.zero3, v3(1, 1, 1), rl.Color.white);
    for ([_]f32{ -1, 1 }) |s| {
        const balance = speech.footfall(s).lift + speech.fan * (0.181 + 0.027 * s);
        for ([_]rl.Color{ deep, hex(0x495778), hex(0x596f83), hex(0x738999) }, 0..) |dye, i| {
            const k: f32 = @floatFromInt(i);
            const root = v3(s * (0.177 + 0.012 * k), 1.082, -0.085 + 0.063 * k);
            const fan = (1 - 0.25 * k) * (drift - 0.032 * s * wake + 0.018 * laugh);
            const spread = (1 - 0.16 * k) * balance + 0.012 * @sin(t * 1.27 + 0.71 * k + s);
            const tip = v3(s * (0.122 + 0.044 * k + spread), 0.344 + 0.079 * k + fan + 0.32 * spread, -0.523 + 0.158 * k);
            blade(r, torso, .feather, root, tip, v3(s, 0, 0), 0.142 - 0.009 * k, 0.052, dye);
        }
        for ([_]rl.Color{ hex(0x586884), hex(0x798d9e), hex(0x9eacb1) }, 0..) |color, i| {
            const k: f32 = @floatFromInt(i);
            const root = v3(s * 0.172, 1.087, -0.054 + 0.063 * k);
            const tip = v3(s * (0.262 + 0.010 * k + 0.45 * balance), 0.566 + 0.081 * k + 0.48 * drift, -0.381 + 0.166 * k);
            blade(r, torso, .feather, root, tip, v3(s, 0, 0), 0.107 - 0.008 * k, 0.044, color);
        }
        blade(r, torso, .feather, v3(s * 0.065, 0.815, -0.216), v3(s * 0.117 + 0.082 * wake, 0.448 + drift, -0.727), v3(0, -1, 0), 0.113, 0.036, deep);
    }
    blade(r, torso, .feather, v3(0, 0.900, -0.247), v3(0.102 * wake, 0.483 + drift, -0.817), v3(0, -1, 0), 0.117, 0.032, hex(0x485572));
    r.setHem(speech.hem());
    torso.solid(r, .mantle, v3(0, cloth.mantle_origin, 0), v3(1, 1, 1), rl.Color.white);
    r.setHem(@splat(0));
    const brooch = torso.turned(v3(0, 1.208, 0.273), 0, -0.65);
    brooch.solid(r, .ball, m.zero3, v3(0.082, 0.085, 0.027), binding);
    brooch.solid(r, .ring, v3(0, 0, 0.008), v3(0.078, 0.081, 0.096), hex(0xb47a43));
    sprig(r, brooch.turned(v3(0, 0, 0.029), 0, 0));

    const pause = @mod(t, 16.0);
    const idle = m.smoothstep(0.71, 0, speech.focus);
    const scan = hold(pause, 2.6, 3.1, 5.7, 6.5) * idle;
    const listen = hold(pause, 9.1, 9.5, 11.0, 12.3) * idle;
    const chin = if (mien.chin > 0) (0.195 - 0.55 * mien.shake) * mien.chin else -0.36 * mien.chin;
    const tilt = -0.082 * scan + 0.122 * listen + 0.225 * speech.focus + speech.tracking + speech.nod + chin + 0.035 * laugh;
    const glance = 0.8 * turn + 0.49 * scan - 0.26 * listen;
    const cant = -0.047 + 0.19 * listen + 0.14 * speech.focus - 0.11 * wake - 0.72 * speech.nod;
    const draw_back = 0.29 * speech.withdraw;
    const throat = torso.turned(v3(0, 1.279 + 0.042 * speech.withdraw, 0.014), glance * 0.38, tilt * 0.34 - draw_back);
    const rise = 1 + 0.17 * mien.stretch;
    throat.solid(r, .neck, m.zero3, v3(1 - 0.08 * mien.stretch, rise, 1), rl.Color.white);
    const h = throat.turned(v3(0, 0.699 * rise, 0.174), glance * 0.62, 0.046 + tilt * 0.66 + draw_back).tilted(cant);
    h.solid(r, .crown, m.zero3, v3(1, 1, 1), rl.Color.white);
    const hinge = v3(0, -0.051, 0.124);
    const jaw = h.turned(hinge, 0, 0.176 * speech.jaw);
    blade(r, h, .bill, hinge, v3(0, -0.078, 0.749), m.up3, 0.075, 0.083, hex(0xda9645));
    blade(r, jaw, .bill, m.zero3, v3(0, -0.027, 0.620), v3(0, -1, 0), 0.074, 0.062, hex(0xa45b37));
    const aperture = eyelid(t, 4.7) * (1 - 0.17 * speech.focus) * (1 - 0.52 * mien.lid);
    const crest = m.lerp(speech.plumes, mien.crest, 0.5);
    for ([_]f32{ -1, 1 }) |s| {
        blade(r, h, .leaf, v3(s * 0.049, -0.010, 0.211), v3(s * 0.043, -0.018, 0.278), v3(s, 1, 0), 0.006, 0.004, leather);
        const eye = h.turned(v3(s * 0.119, 0.019, 0.075), 1.15 * s, 0);
        blade(r, eye, .leaf, v3(-s * 0.046, -0.011, 0), v3(s * 0.049, 0.012, 0), v3(0, 0, 1), 0.004 + 0.022 * aperture, 0.014, pale);
        if (aperture > 0.08) {
            const gaze = v3(-s * (0.008 + 0.008 * speech.focus) + 0.010 * wake, -0.002 - 0.003 * speech.focus - 0.007 * speech.tracking, 0.013);
            eye.solid(r, .ball, gaze, v3(0.010, 0.018 * aperture, 0.006), night);
        }
        const splay = s * (0.14 + 0.067 * crest);
        const cover: f32 = if (s < 0) 0.032 else 0;
        blade(r, h, .feather, v3(s * (0.116 + 0.52 * cover), 0.022, 0.055 - cover), v3(splay - cover + 0.027 * wake, 0.037 + 0.36 * drift + 0.068 * crest, -0.329), v3(s, 0, 0), 0.028, 0.013, deep);
        blade(r, h, .feather, v3(s * 0.060, 0.083, 0.066), v3(splay + 0.067 * wake, 0.143 + drift + 0.15 * crest, -0.467 + 0.05 * crest + 0.032 * s), v3(0, -1, 0), 0.053, 0.034, deep);
    }
    blade(r, h, .feather, v3(0, 0.058, 0.088), v3(0.015 + 0.108 * wake, 0.323 + 1.45 * drift + 0.165 * speech.plumes, -0.650 + 0.17 * speech.plumes), v3(0, -1, 0), 0.064, 0.061, hex(0x943f50));
}

fn packAt(f: Frame) Frame {
    const lean = 0.55;
    return .{
        .o = f.at(v3(-0.245, 0.477, -0.393)),
        .x = m.scale(m.add(m.scale(f.x, @cos(lean)), m.scale(f.y, -@sin(lean))), 0.86),
        .y = m.scale(m.add(m.scale(f.y, @cos(lean)), m.scale(f.x, @sin(lean))), 0.86),
        .z = m.scale(f.z, 0.86),
    };
}

pub fn slung(r: *gfx.Renderer, f: Frame) void {
    if (!f.visible(r)) return;
    const pack = packAt(f);
    gear(r, pack, Kit.carried);
    const anchors = [_][2]m.Vec3{
        .{ v3(0.168, 1.165, -0.035), v3(0.090, 0.780, 0) },
        .{ v3(-0.165, 0.832, -0.015), v3(0.025, 0.230, 0) },
    };
    for (anchors) |pair| {
        const a = f.at(pair[0]);
        const b = pack.at(pair[1]);
        const along = m.sub(b, a);
        const normal = m.norm(m.cross(f.x, along));
        const size = m.len(f.y);
        r.part(.block, m.mix(a, b, 0.5), m.scale(m.norm(m.cross(along, normal)), 0.044 * size), m.scale(along, 0.5), m.scale(normal, 0.013 * size), leather);
    }
}

/// A leather bag of clubs nobody else wanted.
pub fn bag(r: *gfx.Renderer, f: Frame) void {
    if (!f.visible(r)) return;
    gear(r, f, Kit.grounded);
}

const Kit = struct {
    const carried = 3.58;
    const grounded = 1.53;
    const radius = 0.014;
    const base = v3(0, 0.019, 0);
    const lip = v3(0.107, 0.862, -0.043);
    const clubs = [_]struct { m.Vec3, f32, swing.Club }{
        .{ v3(-0.050, 1.252, -0.046), 2.03, .i5 },
        .{ v3(0.269, 1.295, -0.153), 1.74, .w3 },
        .{ v3(0.240, 1.188, 0.172), 0.28, .putter },
        .{ v3(0.050, 1.006, -0.086), 4.00, .sw },
    };

    fn clubHead(f: Frame, tip: m.Vec3, angle: f32) Frame {
        return f.turned(tip, angle + std.math.pi, std.math.pi + 0.24);
    }

    fn collider(f: Frame) drape.Pack {
        var pack = drape.Pack{ .axis = .{ f.at(base), f.at(lip) }, .heads = undefined };
        for (clubs, &pack.heads) |club, *center| {
            const face = clubHead(f, club[0], club[1]);
            center.* = face.at(v3(if (club[2].kind() == .wood) 0.048 else 0, 0, 0.048));
        }
        return pack;
    }

    fn frame(f: Frame, pocket_angle: f32) Frame {
        const y = m.norm(m.sub(f.at(lip), f.at(base)));
        const x = m.norm(m.cross(f.turned(m.zero3, pocket_angle, 0).z, y));
        const size = m.len(f.y);
        return .{ .o = f.at(base), .x = m.scale(x, size), .y = m.scale(y, size), .z = m.scale(m.cross(y, x), size) };
    }

    fn shaftAt(tip: m.Vec3, y: f32) m.Vec3 {
        const axis = m.norm(m.sub(lip, base));
        const reach = m.sub(tip, lip);
        const height = m.dot(reach, axis);
        const radial = m.norm(m.mad(reach, axis, -height));
        const seat = m.mad(lip, radial, 0.093);
        return m.mix(seat, tip, (y - m.len(m.sub(lip, base))) / height);
    }
};

fn gear(r: *gfx.Renderer, f: Frame, pocket_angle: f32) void {
    const case = Kit.frame(f, pocket_angle);
    case.solid(r, .satchel, m.zero3, v3(1, 1, 1), rl.Color.white);
    case.solid(r, .ball, v3(0, 0.490, 0.212), v3(0.019, 0.019, 0.012), brass);
    sprig(r, case.turned(v3(0, 0.378, 0.201), 0, 0));
    for (Kit.clubs) |item| {
        const tip, const angle, const club = item;
        const start = Kit.shaftAt(tip, 0.650);
        f.span(r, .tube, start, tip, Kit.radius, hex(0xb6916c));
        const shaft = m.norm(m.sub(tip, start));
        f.span(r, .tube, m.mad(tip, shaft, -0.095), tip, 0.019, binding);
        f.span(r, .tube, m.mad(tip, shaft, -0.106), m.mad(tip, shaft, -0.088), 0.020, brass);
        clubFace(r, Kit.clubHead(f, tip, angle), club);
    }
}

test "the shafts clear one another and the divider inside both orientations of the bag" {
    const f = Frame.standing(m.zero3, m.heading(0), 1);
    const d = cloth.divider;
    for ([_]f32{ Kit.carried, Kit.grounded }) |angle| {
        const bar = Kit.frame(f, angle).turned(d.at, -d.angle, 0);
        for (Kit.clubs, 0..) |club, i| {
            const lo = f.at(Kit.shaftAt(club[0], d.at.y - d.half.y));
            const hi = f.at(Kit.shaftAt(club[0], d.at.y + d.half.y));
            const a = m.dot(m.sub(lo, bar.o), bar.x);
            const b = m.dot(m.sub(hi, bar.o), bar.x);
            try std.testing.expect(a * b > 0 and @min(@abs(a), @abs(b)) > d.half.x + Kit.radius);
            for (Kit.clubs[0..i]) |other| {
                const p = f.at(Kit.shaftAt(other[0], d.at.y));
                try std.testing.expect(m.len(m.sub(m.mix(lo, hi, 0.5), p)) > 2 * Kit.radius);
            }
        }
    }
}

fn clubFace(r: *gfx.Renderer, head: Frame, club: swing.Club) void {
    const unit: gfx.Unit = switch (club.kind()) {
        .wood => .wood,
        .putter => .putter,
        .iron => .iron,
    };
    const width: f32 = switch (club) {
        .w3 => 0.90,
        .w5 => 0.82,
        .sw, .pw => 1.22,
        else => 1,
    };
    head.solid(r, unit, m.zero3, v3(width, 1, 1), rl.Color.white);
}

test "the face meets the back of the ball without losing speed at impact" {
    const center = ballCenter(v3(0, 0, stance), ball_radius);
    for (std.enums.values(swing.Club)) |club| {
        const power = Swing.windUp(club == .putter, 1);
        const before = Swing.through(power, Swing.contact - 0.0001).stroke(club);
        const impact = Swing.through(power, Swing.contact).stroke(club);
        const after = Swing.through(power, Swing.contact + 0.0001).stroke(club);
        try std.testing.expect(before.tip.x > impact.tip.x and after.tip.x < impact.tip.x);
        try std.testing.expectApproxEqRel(before.tip.x - impact.tip.x, impact.tip.x - after.tip.x, 0.005);
        const face = switch (club.kind()) {
            .wood => v3(-0.021, 0.004, 0.050),
            .putter => v3(-0.025, 0.017, 0.050),
            .iron => v3(-0.015, -0.016, 0.050),
        };
        const mark = m.add(impact.tip, face);
        try std.testing.expect(mark.x > 0);
        try std.testing.expectApproxEqAbs(ball_radius, m.len(m.sub(mark, center)), 0.003);
    }
}

test "both hands reach the grip and the shaft clears the hood throughout a swing" {
    const body = Frame{ .o = m.zero3, .x = v3(1, 0, 0), .y = m.up3, .z = v3(0, 0, 1) };
    for ([_]swing.Club{ .w1, .i5, .putter }) |club| {
        for ([_]f32{ 0.05, 0.25, 0.5, 0.75, 1 }) |amount| {
            const power = Swing.windUp(club == .putter, amount);
            for (0..181) |i| {
                const t = Swing.contact * @as(f32, @floatFromInt(i)) / 40;
                const shot = Swing.through(power, t).stroke(club);
                try std.testing.expectApproxEqAbs(@as(f32, 0), m.dot(shot.line, shot.normal), 1e-5);
                try std.testing.expectApproxEqAbs(@as(f32, club_length), m.len(m.sub(shot.tip, shot.grip)), 1e-5);
                const torso = body.turned(shot.hips, shot.twist, shot.bow);
                const head = hoodAt(body, torso, shot.nod);
                const near = m.clamp(m.dot(m.sub(head, shot.grip), shot.line), -0.14, club_length);
                try std.testing.expect(m.len(m.sub(head, m.mad(shot.grip, shot.line, near))) > 0.37);
                for ([_]f32{ -1, 1 }) |side| {
                    try std.testing.expect(m.len(m.sub(shot.palm(side), head)) > 0.40);
                    try std.testing.expect(m.len(m.sub(shot.palm(side), torso.at(shoulderAt(side)))) <= 2 * arm_segment);
                }
            }
        }
    }
}

test "cocking the head preserves the gaze, scale and handedness" {
    for (std.enums.values(Look)) |look| {
        const head = Frame.standing(m.zero3, m.heading(1.3), look.size()).turned(hood_origin, -0.4, 0.3);
        for ([_]f32{ -0.2, 0, 0.2 }) |angle| {
            const tilted = head.tilted(angle);
            try std.testing.expectEqual(head.o, tilted.o);
            try std.testing.expectEqual(head.z, tilted.z);
            try std.testing.expectApproxEqAbs(look.size(), m.len(tilted.x), 1e-5);
            try std.testing.expect(m.len(m.sub(m.cross(tilted.y, tilted.x), m.scale(head.z, look.size()))) < 1e-5);
        }
    }
}

test "the leg can reach the ankle and neither edge of a boot sinks on recovery" {
    const body = Frame.standing(m.zero3, m.heading(0), 1);
    for ([_]f32{ 0, 0.25, 0.5, 0.75, 1 }) |pace| {
        for ([_]f32{ 0, 0.25, 0.5, 0.75, 1 }) |weight| {
            for (0..121) |i| {
                const phase = @as(f32, @floatFromInt(i)) / 120;
                const g = Gait{ .phase = phase, .pace = pace, .weight = weight, .time = phase * 13 };
                const hips = m.add(v3(0, 0.70, 0), g.load());
                for (0..2) |side| {
                    const leg = g.step(side);
                    const boot = leg.boot(body);
                    const hip = body.at(m.add(hips, leg.socket));
                    try std.testing.expect(m.len(m.sub(boot.at(Leg.ankle), hip)) < Leg.thigh + Leg.shin);
                    try std.testing.expect(boot.at(v3(0, -Leg.sole, Leg.toe)).y >= -1e-6);
                    try std.testing.expect(boot.at(v3(0, -Leg.sole, -Leg.heel)).y >= -1e-6);
                }
            }
        }
    }
}

test "a planted boot holds its position as the golfer passes over it" {
    for ([_]f32{ 0, 0.5, 1 }) |pace| {
        for (0..2) |i| {
            const mid: f32 = if (i == 0) 0 else 0.5;
            const planted = Gait{ .phase = mid, .pace = pace, .weight = 1 };
            for ([_]f32{ -0.25, 0, 0.25 }) |distance| {
                const gait = Gait{ .phase = mid + distance / Gait.strideLength(pace), .pace = pace, .weight = 1 };
                const step = gait.step(i);
                try std.testing.expectApproxEqAbs(-distance, step.foot.z - planted.step(i).foot.z, 1e-5);
                try std.testing.expectApproxEqAbs(@as(f32, Leg.sole), step.foot.y, 1e-5);
            }
        }
    }
}

test "stopping holds the loaded boot until the other lands, then takes a gathering step" {
    const dt = 1.0 / 120.0;
    const body = Frame.standing(m.zero3, m.heading(0), 1);
    for ([_]f32{ 0.15, 0.5, 1 }) |pace| for (0..60) |i| {
        var g = Gait{ .moving = true, .phase = @as(f32, @floatFromInt(i)) / 60, .pace = pace, .weight = 1 };
        const initial = [2]Leg{ g.step(0), g.step(1) };
        var landed = [2]bool{ false, false };
        for (0..60) |_| {
            g.travel(0, 6.2, dt);
            for (0..2) |side| {
                const leg = g.step(side);
                const rest = (Gait{}).step(side);
                if (leg.foot.y == Leg.sole and leg.foot.z == rest.foot.z) landed[side] = true;
                if (g.step(1 - side).foot.y > Leg.sole and initial[side].foot.y == Leg.sole) try std.testing.expectEqual(initial[side].foot, leg.foot);
                const boot = leg.boot(body);
                try std.testing.expect(boot.at(v3(0, -Leg.sole, Leg.toe)).y >= -1e-6);
                try std.testing.expect(boot.at(v3(0, -Leg.sole, -Leg.heel)).y >= -1e-6);
                const hip = leg.hipAt(body, m.add(v3(0, 0.70, 0), g.load()), boot.at(Leg.ankle));
                try std.testing.expect(m.len(m.sub(hip, boot.at(Leg.ankle))) < Leg.thigh + Leg.shin);
            }
        }
        try std.testing.expect(landed[0] and landed[1]);
    };
}

test "the golfer settles into a hand at the brow, keeping both boots planted, then looks up" {
    const base = Frame.standing(m.zero3, m.heading(0.4), 1);
    var previous: ?Rig = null;
    var rested = false;
    var looked = false;
    for (0..504) |i| {
        const t = @as(f32, @floatFromInt(i)) / 120;
        const a = rig(base, .{ .holed = .{ .t = t, .over_par = 2 } });
        const hand = m.sub(a.palms[0], a.head.o);
        if (m.len(hand) < 0.39 and a.head.z.y < -0.5) rested = true;
        if (rested and m.dot(a.head.z, base.x) > 0.7 and a.head.z.y > 0) looked = true;
        try std.testing.expect(m.len(hand) > 0.335);
        for (a.legs, a.palms, [_]f32{ -1, 1 }, 0..) |leg, palm, side, j| {
            const boot = leg.boot(a.body);
            try std.testing.expectEqual(Leg.rest(side).boot(base), boot);
            try std.testing.expect(m.len(m.sub(a.torso.at(shoulderAt(side)), palm)) <= 2 * arm_segment);
            if (previous) |last| try std.testing.expect(m.len(m.sub(a.elbows[j], last.elbows[j])) < 0.05);
        }
        previous = a;
    }
    try std.testing.expect(looked);
}

test "a landing takes the load on bent knees with both soles down and hands in reach" {
    const base = Frame.standing(m.zero3, m.heading(0), 1);
    var airborne = false;
    var loaded = false;
    for (0..360) |i| {
        const t = @as(f32, @floatFromInt(i)) / 120;
        const a = rig(base, .{ .holed = .{ .t = t, .over_par = -2 } });
        const jump = leap(t);
        if (jump.height > 0) airborne = true;
        if (airborne and jump.bend > 0.5) loaded = true;
        for (a.legs, a.palms, [_]f32{ -1, 1 }) |leg, palm, side| {
            const boot = leg.boot(a.body);
            const toe = boot.at(v3(0, -Leg.sole, Leg.toe));
            const heel = boot.at(v3(0, -Leg.sole, -Leg.heel));
            try std.testing.expect(@min(toe.y, heel.y) >= -1e-6);
            if (jump.bend > 0) try std.testing.expectApproxEqAbs(@as(f32, 0), @max(toe.y, heel.y), 1e-6);
            try std.testing.expect(m.len(m.sub(a.torso.at(shoulderAt(side)), palm)) <= 2 * arm_segment);
        }
    }
    try std.testing.expect(loaded);
}

test "neither scarf end crosses the hood during a drive from either wind direction" {
    const base = Frame.standing(v3(17, 1, -312), m.heading(1.2), 1);
    for ([_]f32{ -1, 1 }) |side| {
        var fabric = drape.Fabric{};
        for (0..180) |i| {
            const t = @as(f32, @floatFromInt(i)) / 60;
            const stroke = if (t < 1) Swing.back(t) else Swing.through(1, t - 1);
            const a = rig(base, .{ .swing = .{ .s = stroke, .club = .w1 } });
            const mount = a.mount();
            fabric.update(mount, v3(side * 8, 0, -3), t, 1.0 / 60.0);
            for (0..2) |tail| {
                const scarf = fabric.edges(mount, tail);
                for (scarf[3..], scarf[2..drape.spans]) |pair, previous| {
                    for (pair, previous) |p, q| {
                        try std.testing.expect(m.len(m.sub(p, a.head.o)) > 0.30);
                        try std.testing.expect(m.len(m.sub(p, q)) < 0.12);
                    }
                }
            }
        }
    }
}

test "the trail heel releases around a fixed toe without stretching either leg" {
    var g = try Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    const body = Frame.standing(g.tee(), m.heading(0), 1);
    const toe = v3(0, -Leg.sole, Leg.toe);
    for ([_]bool{ false, true }) |putting| {
        const stance_legs = Leg.address(putting);
        const planted = stance_legs[1].boot(body).at(toe);
        for ([_]f32{ 0.25, 0.5, 0.75, 1 }) |power| {
            var release: f32 = 0;
            for (0..181) |i| {
                const t = Swing.contact * @as(f32, @floatFromInt(i)) / 40;
                const shot = Swing.through(Swing.windUp(putting, power), t).stroke(if (putting) .putter else .w1);
                if (t <= 2 * Swing.contact) try std.testing.expect(shot.follow >= release);
                if (putting) try std.testing.expectEqual(@as(f32, 0), shot.follow);
                release = shot.follow;
                for (stance_legs, 0..) |leg, i_leg| {
                    const boot = leg.planted(body, &g, if (i_leg == 1) shot.follow else 0);
                    if (i_leg == 1) try std.testing.expect(m.len(m.sub(boot.at(toe), planted)) < 1e-5);
                    const ankle = boot.at(Leg.ankle);
                    const hip = body.at(m.add(shot.hips, leg.socket));
                    try std.testing.expect(m.len(m.sub(ankle, hip)) <= Leg.thigh + Leg.shin);
                }
            }
        }
    }
}

test "a bunker stance seats the boots independently and keeps both toes planted" {
    var g = try Ground.init(std.testing.allocator, &@import("courses.zig").hole);
    defer g.deinit();
    for ([_]m.Vec3{ g.seat(48, -331), g.seat(51.3, -329.7), g.seat(44.2, -326.4) }) |pos| {
        for (0..12) |i| {
            const body = Frame.standing(pos, m.heading(m.radians(30 * @as(f32, @floatFromInt(i)))), 1);
            for (Leg.address(false)) |leg| {
                const boot = leg.planted(body, &g, 0);
                const toe = v3(0, -Leg.sole, Leg.toe);
                const at = boot.at(toe);
                try std.testing.expectApproxEqAbs(g.heightAt(at.x, at.z), at.y, 0.0001);
                try std.testing.expect(m.dot(boot.y, m.up3) > 0);
                try std.testing.expect(m.len(m.sub(leg.planted(body, &g, 1).at(toe), at)) < 0.0001);
                const ankle = boot.at(Leg.ankle);
                const hip = leg.hipAt(body, Swing.back(1).stroke(.w1).hips, ankle);
                try std.testing.expect(m.len(m.sub(hip, ankle)) < Leg.thigh + Leg.shin);
            }
        }
    }
}
