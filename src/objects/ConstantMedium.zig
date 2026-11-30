const std = @import("std");
const vec = @import("../vec.zig");
const Object = @import("../object.zig").Object;
const Material = @import("../material.zig").Material;
const IsotropicOptions = @import("../materials/Isotropic.zig").Options;
const Texture = @import("../texture.zig").Texture;
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");

const Self = @This();

const TextureOrColor = union(enum) {
    texture: Texture,
    color: vec.Color,
};

pub const Options = struct {
    boundary: *Object,
    density: f64,
    material: IsotropicOptions,
    rand: std.Random,
};

boundary: *Object,
neg_inv_density: f64,
material: Material,
rand: std.Random,

pub fn init(options: Options) !Self {
    return .{
        .boundary = options.boundary,
        .neg_inv_density = -1 / options.density,
        .material = try .init(.isotropic, options.material),
        .rand = options.rand,
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.boundary.boundingBox();
}

pub fn hit(self: Self, ray: Ray, ray_t: Interval) ?Hit {
    var rec1 = self.boundary.hit(ray, .universe) orelse return null;
    var rec2 = self.boundary.hit(
        ray,
        .{ .min = rec1.t + 0.0001, .max = std.math.inf(f64) },
    ) orelse return null;

    if (rec1.t < ray_t.min) rec1.t = ray_t.min;
    if (rec2.t > ray_t.max) rec2.t = ray_t.max;

    if (rec1.t >= rec2.t) return null;

    if (rec1.t < 0) rec1.t = 0;

    const ray_length = vec.length(ray.direction);
    const distance_inside_boundary = (rec2.t - rec1.t) * ray_length;
    const hit_distance = self.neg_inv_density * @log(self.rand.float(f64));

    if (hit_distance > distance_inside_boundary) return null;

    const t = rec1.t + hit_distance / ray_length;

    return .{
        .t = t,
        .p = ray.at(t),
        .normal = .{ 1, 0, 0 },
        .front_face = true,
        .mat = &self.material,
    };
}
