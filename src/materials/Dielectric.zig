const std = @import("std");
const Ray = @import("../Ray.zig");
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const Scatter = @import("../Scatter.zig");
const Color = vec.Color;

albedo: Color = .{ 1.0, 1.0, 1.0 },
refraction_index: vec.Float,

pub const Options = struct {
    albedo: Color = .{ 1, 1, 1 },
    refraction_index: vec.Float,
};

pub fn init(options: Options) @This() {
    return .{
        .albedo = options.albedo,
        .refraction_index = options.refraction_index,
    };
}

pub fn scatter(
    self: @This(),
    _: anytype,
    comptime _: u32,
    rand: anytype,
    r_in: Ray,
    rec: Hit,
) ?Scatter {
    const refraction_index: vec.Float = if (rec.front_face) (1.0 / self.refraction_index) else self.refraction_index;

    const unit_direction = vec.unit(r_in.direction);
    const cos_theta = @min(vec.dot(-unit_direction, rec.normal), 1.0);
    const sin_theta = @sqrt(1.0 - cos_theta * cos_theta);

    const cannot_refract = refraction_index * sin_theta > 1.0;
    var direction: vec.Vec3 = undefined;

    if (cannot_refract or reflectance(cos_theta, refraction_index) > rand.float(vec.Float)) {
        direction = vec.reflect(unit_direction, rec.normal);
    } else {
        direction = vec.refract(unit_direction, rec.normal, refraction_index);
    }

    return .{
        .attenuation = self.albedo,
        .behaviour = .{
            .specular = .{
                .ray = .init(rec.p, direction, r_in.time),
            },
        },
    };
}

fn reflectance(cosine: vec.Float, refraction_index: vec.Float) vec.Float {
    // Schlick approximation
    var r0 = (1 - refraction_index) / (1 + refraction_index);
    r0 = r0 * r0;
    return r0 + (1 - r0) * std.math.pow(vec.Float, 1 - cosine, 5);
}
