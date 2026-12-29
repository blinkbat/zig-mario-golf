const std = @import("std");
const m = @import("mathx.zig");
const ui = @import("ui.zig");
const audio = @import("audio.zig");
const figure = @import("figure.zig");
const Input = @import("input.zig").Input;

pub const Line = [:0]const u8;
pub const Tone = enum { brag, jab, shrug };
pub const Reply = struct {
    tone: Tone,
    say: Line,
    back: Line = "",
    quiet: bool = false,
    follow: ?*const Script = null,
};
pub const Script = struct {
    lines: []const Line,
    replies: []const Reply = &.{},
    air: figure.Air = .plain,

    pub fn checkText(s: Script) !void {
        try std.testing.expect(s.lines.len > 0);
        for (s.lines) |line| try checkLine(line, 110);
        for (s.replies, 0..) |r, i| {
            try checkLine(r.say, 48);
            if (r.back.len > 0) try checkLine(r.back, 110);
            if (r.follow) |next| {
                try std.testing.expect(r.back.len > 0 and next.replies.len >= 2);
                try next.checkText();
                for (next.replies) |reply| try std.testing.expect(reply.back.len > 0 and !reply.quiet);
            }
            for (s.replies[0..i]) |other| try std.testing.expect(!std.mem.eql(u8, r.say, other.say));
        }
    }

    fn checkLine(line: Line, room: usize) !void {
        errdefer std.debug.print("{s}\n", .{line});
        try std.testing.expect(line.len > 0 and line.len <= room);
        for (line) |c| try std.testing.expect(std.ascii.isPrint(c));
    }
};

/// Stands for whatever Odette has decided to call you.
pub const nick_mark = "{}";
pub const longest = 160;
const letters_per_second = 46;
const linger = 1.5;
const leading = 1.25;

pub const Talk = struct {
    who: ?Line = null,
    script: Script,
    nick: Line = "",
    /// Moves on by itself once read.
    passing: bool = false,
    line: usize = 0,
    shown: f32 = 0,
    pick: usize = 0,
    answer: ?usize = null,
    answered_for: f32 = 0,
    first: ?usize = null,
    follow: ?*const Script = null,

    pub const End = struct { reply: ?usize };

    pub fn current(t: *const Talk) *const Script {
        return t.follow orelse &t.script;
    }

    pub fn words(t: *const Talk, buf: *[longest]u8) Line {
        const s = t.current();
        const raw = if (t.answer) |i| s.replies[i].back else s.lines[t.line];
        const n = std.mem.replacementSize(u8, raw, nick_mark, t.nick);
        _ = std.mem.replace(u8, raw, nick_mark, t.nick, buf);
        buf[n] = 0;
        return buf[0..n :0];
    }
    fn full(t: *const Talk) f32 {
        var buf: [longest]u8 = undefined;
        return @floatFromInt(t.words(&buf).len);
    }
    fn last(t: *const Talk) bool {
        return t.answer != null or t.line + 1 == t.current().lines.len;
    }
    pub fn asking(t: *const Talk) bool {
        return t.answer == null and t.last() and t.current().replies.len > 0 and t.shown >= t.full();
    }
    pub fn tone(t: *const Talk) ?Tone {
        return if (t.answer) |i| t.current().replies[i].tone else null;
    }

    /// Returns how it ended, on the frame it ends.
    pub fn update(t: *Talk, dt: f32, in: Input) ?End {
        const end = t.full();
        const before: u32 = @intFromFloat(t.shown / 3);
        if (t.answer != null) t.answered_for += dt;
        const revealed = t.shown >= end;
        const waited = t.shown >= end + linger * letters_per_second;
        t.shown += dt * letters_per_second;
        if (t.shown < end and @as(u32, @intFromFloat(t.shown / 3)) != before) audio.playAt(.blip, 0.16, if (t.who != null) 0.8 else 1.4);
        if (!revealed) {
            if (in.hit(.a) or in.hit(.b)) t.shown = end;
            return null;
        }
        if (t.asking()) {
            const replies = t.current().replies;
            const n: i32 = @intCast(replies.len);
            const by = in.step[0] - in.step[1];
            if (by != 0) {
                t.pick = @intCast(@mod(@as(i32, @intCast(t.pick)) + by, n));
                audio.play(.tick);
            }
            if (in.hit(.b)) return .{ .reply = t.first };
            if (!in.hit(.a)) return null;
            if (t.first == null) t.first = t.pick;
            if (replies[t.pick].back.len == 0) return .{ .reply = t.first };
            t.answer = t.pick;
            t.shown = 0;
            audio.play(.confirm);
            return null;
        }
        if (!in.hit(.a) and !in.hit(.b) and !(t.passing and waited)) return null;
        if (!t.last()) {
            t.line += 1;
            t.shown = 0;
        } else if (t.answer) |i| {
            t.follow = t.current().replies[i].follow orelse return .{ .reply = t.first };
            t.line = 0;
            t.shown = 0;
            t.pick = 0;
            t.answer = null;
            t.answered_for = 0;
        } else return .{ .reply = t.first };
        return null;
    }

    /// How far the bill opens and the head dips on the letter being spoken.
    fn voice(t: *const Talk) [2]f32 {
        var buf: [longest]u8 = undefined;
        const line = t.words(&buf);
        const at: usize = @intFromFloat(t.shown);
        if (at >= line.len) return .{ 0, 0 };
        const chew = t.shown * 0.77 + 0.61 * @sin(t.shown * 0.3);
        const jaw = if (std.ascii.isAlphanumeric(line[at])) (0.42 - 0.42 * @cos(chew)) * m.smoothstep(0, 2, t.shown) else 0;
        const beat = t.shown / @min(22, @as(f32, @floatFromInt(line.len)));
        const emphasis: f32 = if (t.answer == null and t.last() and t.current().replies.len > 0) -0.078 else 0.103;
        return .{ jaw, emphasis * m.smoothstep(0, 0.35, beat) * m.smoothstep(1, 0.35, beat) };
    }

    const box = 760;
    const text_size = 28;
    const row = 37;
    pub fn draw(t: *const Talk, time: f32) void {
        var buf: [longest]u8 = undefined;
        const line = t.words(&buf);
        const asked = t.asking();
        const rows = wrap(line, null, 0, 0, box - 68, text_size);
        const choices: f32 = if (asked) @floatFromInt(t.current().replies.len) else 0;
        const text_high = @as(f32, @floatFromInt(rows)) * text_size * leading;
        const h = @max(162, 48 + text_high + choices * row + 18);
        const x = (ui.wide - box) / 2;
        const y = 690 - h;
        ui.panel(x, y, box, h);
        if (t.who) |name| {
            const w = ui.width(.title, name, 25) + 36;
            ui.strip(x + 24, y - 20, w, 40, ui.ink);
            ui.text(.title, name, x + 42, y - 13, 25, ui.gold, .left);
        }
        _ = wrap(line, @intFromFloat(t.shown), x + 34, y + 32, box - 68, text_size);
        if (asked) {
            for (t.current().replies, 0..) |r, i| {
                const on = i == t.pick;
                const ry = y + 40 + text_high + row * @as(f32, @floatFromInt(i));
                if (on) ui.strip(x + 28, ry, ui.width(.title, r.say, 24) + 34, row - 3, ui.coral);
                ui.text(.title, r.say, x + 45, ry + 4, 24, if (on) ui.cream else ui.ink, .left);
            }
        } else if (!t.passing and t.shown >= @as(f32, @floatFromInt(line.len))) {
            const bob = 3 * @sin(time * 6);
            const ty = y + h - 36 + bob;
            ui.tri(.{ x + box - 48, ty }, .{ x + box - 28, ty }, .{ x + box - 38, ty + 12 }, ui.coral);
        }
    }
};

/// Turns Odette toward whatever she is attending to and lets her speak.
pub fn animate(pose: *figure.Speech, to: m.Vec3, face: f32, focus: f32, said: ?*const Talk, air: figure.Air, dt: f32) void {
    const voice: [2]f32 = if (said) |t| t.voice() else .{ 0, 0 };
    pose.face(m.wrapPi(m.yawOf(to) - face) * focus, dt);
    pose.focus = m.lerp(pose.focus, focus, m.ease(5, dt));
    pose.withdraw = m.lerp(pose.withdraw, focus * m.smoothstep(1.70, 1.05, m.len(m.flat(to))), m.ease(12, dt));
    pose.jaw = m.lerp(pose.jaw, voice[0], m.ease(34, dt));
    pose.nod = m.lerp(pose.nod, voice[1], m.ease(15, dt));
    pose.feel(air, dt);
}

/// Sets `s` in lines no wider than `w` and returns how many it took. A null `shown` only measures.
fn wrap(s: Line, shown: ?usize, x: f32, y: f32, w: f32, size: f32) usize {
    var buf: [longest]u8 = undefined;
    var rows: usize = 0;
    var start: usize = 0;
    while (start < s.len) : (rows += 1) {
        var end = s.len;
        while (ui.width(.body, ui.print(&buf, "{s}", .{s[start..end]}), size) > w) end = std.mem.lastIndexOfScalar(u8, s[start..end], ' ').? + start;
        if (shown) |n| {
            const seen = std.math.clamp(n, start, end);
            ui.text(.body, ui.print(&buf, "{s}", .{s[start..seen]}), x, y + @as(f32, @floatFromInt(rows)) * size * leading, size, ui.ink, .left);
        }
        start = if (end < s.len) end + 1 else end;
    }
    return rows;
}

fn press(a: @import("input.zig").Action) Input {
    var in = Input{};
    in.pressed.insert(a);
    return in;
}

test "a question waits for its answer, gives the reply that was picked and then gets the last word" {
    const script = Script{ .lines = &.{ "One.", "Two?" }, .replies = &.{ .{ .tone = .brag, .say = "Yes", .back = "Hello, {}." }, .{ .tone = .shrug, .say = "No", .back = "Oh." } } };
    var t = Talk{ .script = script, .nick = "You", .passing = true };
    for (0..600) |_| try std.testing.expect(t.update(1.0 / 60.0, .{}) == null);
    try std.testing.expect(t.asking());
    var down = Input{};
    down.step[1] = -1;
    _ = t.update(0, down);
    try std.testing.expectEqual(@as(usize, 1), t.pick);
    _ = t.update(0, down);
    try std.testing.expectEqual(@as(usize, 0), t.pick);
    try std.testing.expect(t.update(0, press(.a)) == null);
    try std.testing.expectEqual(Tone.brag, t.tone().?);
    var buf: [longest]u8 = undefined;
    try std.testing.expectEqualStrings("Hello, You.", t.words(&buf));
    _ = t.update(0, press(.a));
    try std.testing.expectEqual(@as(?usize, 0), t.update(0, press(.a)).?.reply);
}

test "finishing a line cannot also choose an unseen reply" {
    var t = Talk{ .script = .{ .lines = &.{"?"}, .replies = &.{.{ .tone = .jab, .say = "Yes" }} } };
    try std.testing.expect(t.update(0.05, press(.a)) == null);
    try std.testing.expect(t.asking());
    try std.testing.expectEqual(@as(?usize, 0), t.update(0, press(.a)).?.reply);
}

test "saying nothing ends the talk without an answer" {
    var t = Talk{ .script = .{ .lines = &.{"Well?"}, .replies = &.{.{ .tone = .jab, .say = "Well.", .back = "Quite." }} } };
    _ = t.update(0, press(.a));
    try std.testing.expect(t.asking());
    try std.testing.expectEqual(@as(?usize, null), t.update(0, press(.b)).?.reply);
}

test "a follow-up hears its own answer but the first choice still drives the visit" {
    const next = Script{ .lines = &.{ "One more thing.", "Tea?" }, .replies = &.{
        .{ .tone = .shrug, .say = "Please.", .back = "I'll get the kettle." },
        .{ .tone = .jab, .say = "No thanks.", .back = "All right." },
    } };
    const opening = Script{ .lines = &.{"Staying?"}, .replies = &.{
        .{ .tone = .jab, .say = "No.", .back = "Goodbye." },
        .{ .tone = .brag, .say = "Yes.", .back = "Good!", .follow = &next },
    } };
    var t = Talk{ .script = opening, .pick = 1 };
    for (0..7) |_| try std.testing.expect(t.update(0, press(.a)) == null);
    try std.testing.expect(t.asking());
    try std.testing.expectEqual(@as(usize, 0), t.pick);
    var buf: [longest]u8 = undefined;
    try std.testing.expectEqualStrings("Tea?", t.words(&buf));
    var skipped = t;
    try std.testing.expectEqual(@as(?usize, 1), skipped.update(0, press(.b)).?.reply);
    try std.testing.expect(t.update(0, press(.a)) == null);
    try std.testing.expectEqual(Tone.shrug, t.tone().?);
    try std.testing.expectEqualStrings("I'll get the kettle.", t.words(&buf));
    try std.testing.expect(t.update(0, press(.a)) == null);
    try std.testing.expectEqual(@as(?usize, 1), t.update(0, press(.a)).?.reply);
}
