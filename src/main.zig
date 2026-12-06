const std = @import("std");

pub fn main(init: std.process.Init) !void {
    _ = init;

    std.debug.print("Hello, world!\n", .{});
}

test main {
    _ = @import("vec.zig");
    _ = @import("record.zig");
    _ = @import("World.zig");
}
