const std = @import("std");
const rl = @import("raylib");
const audio = @import("audio.zig");
const input = @import("input.zig");
const ui = @import("ui.zig");
const Game = @import("game.zig").Game;
const shots = @import("shots.zig");

pub fn main() !void {
    const alloc = std.heap.c_allocator;
    const args = try std.process.argsAlloc(alloc);
    defer std.process.argsFree(alloc, args);
    const pacing = args.len > 1 and std.mem.eql(u8, args[1], "--pace");
    const shooting = pacing or args.len > 1 and std.mem.eql(u8, args[1], "--shot");

    rl.setTraceLogLevel(.warning);
    rl.setConfigFlags(.{ .msaa_4x_hint = true, .window_resizable = true, .vsync_hint = !shooting, .window_hidden = shooting });
    rl.initWindow(1280, 720, "Greenhorn");
    defer rl.closeWindow();
    rl.setExitKey(.null);
    ui.init();
    defer ui.deinit();
    if (pacing) return shots.pace();
    if (shooting) return shots.run(if (args.len > 2) args[2] else null);

    audio.init();
    defer audio.deinit();
    const game = try alloc.create(Game);
    defer alloc.destroy(game);
    game.init(true);
    defer game.deinit();
    while (!rl.windowShouldClose()) {
        if (rl.isKeyPressed(.f11)) rl.toggleBorderlessWindowed();
        const dt = @min(rl.getFrameTime(), 1.0 / 20.0);
        game.update(dt, input.poll(dt));
        game.draw();
        rl.endDrawing();
    }
}

test {
    _ = @import("drape.zig");
    _ = @import("mathx.zig");
    _ = @import("shaders.zig");
    _ = @import("gfx.zig");
    _ = @import("ground.zig");
    _ = @import("courses.zig");
    _ = @import("scenery.zig");
    _ = @import("lounge.zig");
    _ = @import("golfer.zig");
    _ = @import("ball.zig");
    _ = @import("swing.zig");
    _ = @import("figure.zig");
    _ = @import("tailoring.zig");
    _ = @import("plate.zig");
    _ = @import("input.zig");
    _ = @import("ui.zig");
    _ = @import("play.zig");
    _ = @import("talk.zig");
    _ = @import("banter.zig");
    _ = @import("hub.zig");
    _ = @import("save.zig");
    _ = @import("social.zig");
    _ = @import("club_book.zig");
    _ = @import("audio.zig");
    _ = @import("game.zig");
    _ = @import("shots.zig");
    _ = @import("feel_test.zig");
}
