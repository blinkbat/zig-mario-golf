const std = @import("std");

const stack_bytes = 64 * 1024 * 1024;

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const raylib = b.dependency("raylib_zig", .{
        .target = target,
        .optimize = optimize,
        .linux_display_backend = .X11,
    });
    const root = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "raylib", .module = raylib.module("raylib") }},
    });
    root.linkLibrary(raylib.artifact("raylib"));
    for ([_][]const u8{ "IMFell-Regular.ttf", "IMFell-Italic.ttf" }) |font|
        root.addAnonymousImport(font, .{ .root_source_file = b.path(b.fmt("assets/{s}", .{font})) });

    const exe = addGame(b, root);
    b.installArtifact(exe);
    const run = b.addRunArtifact(exe);
    run.step.dependOn(b.getInstallStep());
    run.setCwd(b.path("."));
    if (b.args) |args| run.addArgs(args);
    b.step("run", "Play Greenhorn").dependOn(&run.step);

    const filters = b.option([]const []const u8, "test-filter", "Run only the tests whose names contain these strings") orelse &.{};
    const tests = b.addTest(.{ .root_module = root, .filters = filters });
    tests.stack_size = stack_bytes;
    checkTestRoster(b);
    b.step("test", "Run the unit tests").dependOn(&b.addRunArtifact(tests).step);

    const check = b.step("check", "Type-check the game and its tests");
    check.dependOn(&addGame(b, root).step);
    check.dependOn(&b.addTest(.{ .root_module = root }).step);
}

fn addGame(b: *std.Build, root: *std.Build.Module) *std.Build.Step.Compile {
    const exe = b.addExecutable(.{ .name = "greenhorn", .root_module = root });
    exe.stack_size = stack_bytes;
    return exe;
}

fn checkTestRoster(b: *std.Build) void {
    const main = b.build_root.handle.readFileAlloc(b.allocator, "src/main.zig", 1 << 20) catch @panic("src/main.zig is unreadable");
    const at = std.mem.indexOf(u8, main, "\ntest {") orelse @panic("src/main.zig has no test block");
    var dir = b.build_root.handle.openDir("src", .{ .iterate = true }) catch @panic("src is unreadable");
    defer dir.close();
    var it = dir.iterate();
    while (it.next() catch @panic("src is unreadable")) |entry| {
        if (!std.mem.endsWith(u8, entry.name, ".zig") or std.mem.eql(u8, entry.name, "main.zig")) continue;
        if (std.mem.indexOf(u8, main[at..], b.fmt("@import(\"{s}\")", .{entry.name})) == null)
            std.debug.panic("src/main.zig's test block does not list {s}, so its tests would never run", .{entry.name});
    }
}
