const std = @import("std");
const Ray = @import("../Ray.zig");
const Texture = @import("../texture.zig").Texture;
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const OrthonormalBasis = @import("../OrthonormalBasis.zig");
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
    const uvw: OrthonormalBasis = .init(rec.normal);
    const scatter_direction = uvw.transform(vec.randomCosineDirection(rand));

    const scattered: Ray = .init(rec.p, vec.unit(scatter_direction), r_in.time);

    return .{
        scattered,
        world.color(self.texture, rec),
        vec.dot(uvw.axis[2], scattered.direction) / std.math.pi,
    };
}

pub fn scatteringPDF(
    _: @This(),
    _: World,
    _: std.Random,
    _: Ray,
    rec: Hit,
    scattered: Ray,
) f64 {
    const cos_theta = vec.dot(rec.normal, vec.unit(scattered.direction));
    return if (cos_theta < 0) 0 else cos_theta / std.math.pi;
}
