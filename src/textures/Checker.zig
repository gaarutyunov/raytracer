const std = @import("std");
const vec = @import("../vec.zig");
const World = @import("../World.zig");
const Hit = @import("../Hit.zig");

scale: vec.Float,
even: u32,
odd: u32,

pub const Options = struct {
    gpa: std.mem.Allocator,
    scale: vec.Float,
    even: u32,
    odd: u32,
};

pub fn init(options: Options) !@This() {
    return .{
        .scale = options.scale,
        .even = options.even,
        .odd = options.odd,
    };
}

pub fn color(self: @This(), world: World, comptime depth: u32, rec: Hit) vec.Color {
    const iu: i64 = @trunc(@floor(rec.u * 2.0 / self.scale));
    const iv: i64 = @trunc(@floor(rec.v / self.scale));
    const is_even = @mod(iu + iv, 2) == 0;

    return if (is_even)
        world.color(self.even, depth + 1, rec)
    else
        world.color(self.odd, depth + 1, rec);
}
