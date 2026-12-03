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

pub fn scatter(
    self: @This(),
    world: World,
    rand: std.Random,
    r_in: Ray,
    rec: Hit,
) ?struct { Ray, vec.Color, f64 } {
    return .{
        .init(rec.p, vec.randomUnit(rand), r_in.time),
        world.color(self.texture, rec),
        1.0 / (4.0 * std.math.pi),
    };
}

pub fn scatteringPDF(
    _: @This(),
    _: World,
    _: std.Random,
    _: Ray,
    _: Hit,
    _: Ray,
) f64 {
    return 1.0 / (4.0 * std.math.pi);
}
