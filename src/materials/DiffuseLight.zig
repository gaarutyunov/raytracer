const std = @import("std");
const Ray = @import("../Ray.zig");
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const World = @import("../World.zig");

texture: u32,

pub const Options = struct { texture: u32 };

pub fn init(opts: Options) @This() {
    return .{
        .texture = opts.texture,
    };
}

pub fn emit(
    self: @This(),
    world: World,
    comptime depth: u32,
    _: Ray,
    rec: Hit,
) vec.Color {
    if (!rec.front_face) return @splat(0);
    return world.color(self.texture, depth + 1, rec);
}
