const std = @import("std");
const vec = @import("../vec.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const World = @import("../World.zig");

const Self = @This();

pub const Options = struct {
    boundary: u32,
    bbox: BoundingBox,
    density: vec.Float,
    material: u32,
};

bbox: BoundingBox,
boundary: u32,
material: u32,
neg_inv_density: vec.Float,

pub fn init(options: Options) Self {
    return .{
        .boundary = options.boundary,
        .bbox = options.bbox,
        .neg_inv_density = -1 / options.density,
        .material = options.material,
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

pub fn hit(
    self: Self,
    world: World,
    comptime depth: u32,
    rand: anytype,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    var rec1 = world.hit(
        self.boundary,
        depth + 1,
        rand,
        ray,
        .universe,
    ) orelse return null;
    var rec2 = world.hit(
        self.boundary,
        depth + 1,
        rand,
        ray,
        .{ .min = rec1.t + 0.0001, .max = std.math.inf(vec.Float) },
    ) orelse return null;

    if (rec1.t < ray_t.min) rec1.t = ray_t.min;
    if (rec2.t > ray_t.max) rec2.t = ray_t.max;

    if (rec1.t >= rec2.t) return null;

    if (rec1.t < 0) rec1.t = 0;

    const ray_length = vec.length(ray.direction);
    const distance_inside_boundary = (rec2.t - rec1.t) * ray_length;
    const hit_distance = self.neg_inv_density * @log(rand.float(vec.Float));

    if (hit_distance > distance_inside_boundary) return null;

    const t = rec1.t + hit_distance / ray_length;

    return .{
        .t = t,
        .p = ray.at(t),
        .normal = .{ 1, 0, 0 },
        .front_face = true,
        .mat = self.material,
    };
}
