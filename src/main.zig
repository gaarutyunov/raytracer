const std = @import("std");
const Camera = @import("Camera.zig");
const vec = @import("vec.zig");
const Scene = @import("Scene.zig");

pub fn main(init: std.process.Init) !void {
    _ = init;

    std.debug.print("Hello, world!\n", .{});
}

test main {
    _ = @import("vec.zig");
}
