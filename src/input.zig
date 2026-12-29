const std = @import("std");
const rl = @import("raylib");
const m = @import("mathx.zig");

pub const Action = enum { a, b, survey, pause };
const Dir = enum { left, right, up, down };

pub const Input = struct {
    /// X right, Y up.
    move: [2]f32 = .{ 0, 0 },
    pressed: std.EnumSet(Action) = .{},
    held: std.EnumSet(Action) = .{},
    /// Steps on press, then repeats while held.
    step: [2]i32 = .{ 0, 0 },
    mute: bool = false,

    pub fn hit(i: *const Input, a: Action) bool {
        return i.pressed.contains(a);
    }
};

const Binding = struct {
    keys: []const rl.KeyboardKey,
    button: rl.GamepadButton,
    key_name: [:0]const u8,
    pad_name: [:0]const u8,
};
const bindings = std.EnumArray(Action, Binding).init(.{
    .a = .{ .keys = &.{ .z, .space, .enter, .j }, .button = .right_face_down, .key_name = "Z", .pad_name = "A" },
    .b = .{ .keys = &.{ .x, .backspace, .k }, .button = .right_face_right, .key_name = "X", .pad_name = "B" },
    .survey = .{ .keys = &.{ .tab, .c }, .button = .right_trigger_1, .key_name = "Tab", .pad_name = "RB" },
    .pause = .{ .keys = &.{ .escape, .p }, .button = .middle_right, .key_name = "Esc", .pad_name = "Start" },
});
const dirs = std.EnumArray(Dir, struct { [2]rl.KeyboardKey, rl.GamepadButton }).init(.{
    .left = .{ .{ .left, .a }, .left_face_left },
    .right = .{ .{ .right, .d }, .left_face_right },
    .up = .{ .{ .up, .w }, .left_face_up },
    .down = .{ .{ .down, .s }, .left_face_down },
});

var on_pad = false;
var repeat = [2]f32{ 0, 0 };
var last = [2]i32{ 0, 0 };

pub fn poll(dt: f32) Input {
    var in = Input{ .mute = rl.isKeyPressed(.m) };
    const pad = rl.isGamepadAvailable(0);
    if (!pad) on_pad = false;
    var dir = std.EnumArray(Dir, f32).initFill(0);
    for (std.enums.values(Dir)) |d| {
        const bind = dirs.get(d);
        for (bind[0]) |k| if (rl.isKeyDown(k)) {
            dir.set(d, 1);
            on_pad = false;
        };
        if (pad and rl.isGamepadButtonDown(0, bind[1])) {
            dir.set(d, 1);
            on_pad = true;
        }
    }
    in.move = .{ dir.get(.right) - dir.get(.left), dir.get(.up) - dir.get(.down) };
    if (pad) {
        const stick = [2]f32{ rl.getGamepadAxisMovement(0, .left_x), -rl.getGamepadAxisMovement(0, .left_y) };
        if (std.math.hypot(stick[0], stick[1]) > 0.22) {
            in.move = .{ m.clamp(in.move[0] + stick[0], -1, 1), m.clamp(in.move[1] + stick[1], -1, 1) };
            on_pad = true;
        }
    }
    for (std.enums.values(Action)) |a| {
        const bind = bindings.get(a);
        for (bind.keys) |k| {
            if (rl.isKeyPressed(k)) {
                in.pressed.insert(a);
                on_pad = false;
            }
            if (rl.isKeyDown(k)) in.held.insert(a);
        }
        if (pad) {
            if (rl.isGamepadButtonPressed(0, bind.button)) {
                in.pressed.insert(a);
                on_pad = true;
            }
            if (rl.isGamepadButtonDown(0, bind.button)) in.held.insert(a);
        }
    }
    for (&in.step, 0..) |*s, i| {
        const now: i32 = if (in.move[i] > 0.55) 1 else if (in.move[i] < -0.55) -1 else 0;
        repeat[i] -= dt;
        if (now != 0 and (now != last[i] or repeat[i] <= 0)) {
            s.* = now;
            repeat[i] = if (now != last[i]) 0.32 else 0.11;
        }
        last[i] = now;
    }
    return in;
}

pub fn glyph(a: Action) [:0]const u8 {
    const bind = bindings.get(a);
    return if (on_pad) bind.pad_name else bind.key_name;
}
