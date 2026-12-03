const std = @import("std");
const Ray = @import("../Ray.zig");
const Texture = @import("../texture.zig").Texture;
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const World = @import("../World.zig");

texture: usize,

pub const Options = struct { texture: usize };

pub fn init(opts: Options) @This() {
    return .{
        .texture = opts.texture,
    };
}

pub fn emit(
    self: @This(),
    world: World,
    _: Ray,
    rec: Hit,
) vec.Color {
    if (!rec.front_face) return @splat(0);
    return world.color(self.texture, rec);
}
