const std = @import("std");
const Ray = @import("../Ray.zig");
const Texture = @import("../texture.zig").Texture;
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");

albedo: vec.Color,
fuzz: f64,

pub const Options = struct { albedo: vec.Color, fuzz: f64 };

pub fn init(options: Options) @This() {
    return .{ .albedo = options.albedo, .fuzz = options.fuzz };
}

pub fn scatter(
    self: @This(),
    _: anytype,
    rand: std.Random,
    r_in: Ray,
    rec: Hit,
) ?struct { Ray, vec.Color, f64 } {
    var reflected = vec.reflect(r_in.direction, rec.normal);
    reflected = vec.unit(reflected) + @as(vec.Vec3, @splat(self.fuzz)) * vec.randomUnit(rand);

    const scattered: Ray = .init(rec.p, reflected, 0);

    if (vec.dot(scattered.direction, rec.normal) > 0) {
        return .{ .init(rec.p, reflected, r_in.time), self.albedo, 0 };
    }

    return null;
}
