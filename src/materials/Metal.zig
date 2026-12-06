const std = @import("std");
const Ray = @import("../Ray.zig");
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const Scatter = @import("../Scatter.zig");

albedo: vec.Color,
fuzz: vec.Float,

pub const Options = struct { albedo: vec.Color, fuzz: vec.Float };

pub fn init(options: Options) @This() {
    return .{ .albedo = options.albedo, .fuzz = options.fuzz };
}

pub fn scatter(
    self: @This(),
    _: anytype,
    comptime _: u32,
    rand: anytype,
    r_in: Ray,
    rec: Hit,
) ?Scatter {
    var reflected = vec.reflect(r_in.direction, rec.normal);
    reflected = vec.unit(reflected) + @as(vec.Vec3, @splat(self.fuzz)) * vec.randomUnit(rand);

    return .{
        .attenuation = self.albedo,
        .behaviour = .{
            .specular = .{
                .ray = .init(rec.p, reflected, r_in.time),
            },
        },
    };
}
