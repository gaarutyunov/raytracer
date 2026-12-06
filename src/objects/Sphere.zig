const std = @import("std");
const Ray = @import("../Ray.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const vec = @import("../vec.zig");
const World = @import("../World.zig");
const OrthonormalBasis = @import("../OrthonormalBasis.zig");
const Vec3 = vec.Vec3;
const Point3 = vec.Point3;

const Self = @This();

pub const Options = union(enum) {
    moving: struct {
        center1: Point3,
        center2: Point3,
        radius: vec.Float,
        material: u32,
    },
    static: struct {
        center: Point3,
        radius: vec.Float,
        material: u32,
    },
};

bbox: BoundingBox,
center: Ray,
radius: vec.Float,
material: u32,

pub fn init(options: Options) !Self {
    return switch (options) {
        .static => |op| .{
            .center = .init(op.center, .{ 0, 0, 0 }, 0),
            .radius = op.radius,
            .material = op.material,
            .bbox = .fromPoints(
                op.center - @as(Vec3, @splat(op.radius)),
                op.center + @as(Vec3, @splat(op.radius)),
            ),
        },
        .moving => |op| {
            const rvec: Vec3 = @splat(op.radius);
            const center: Ray = .init(op.center1, op.center2 - op.center1, 0);
            return .{
                .center = center,
                .radius = op.radius,
                .material = op.material,
                .bbox = .fromBoxes(
                    .fromPoints(center.at(0) - rvec, center.at(0) + rvec),
                    .fromPoints(center.at(1) - rvec, center.at(1) + rvec),
                ),
            };
        },
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

pub fn hit(
    self: Self,
    _: anytype,
    comptime _: u32,
    _: anytype,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    const current_center = self.center.at(ray.time);
    const oc: Vec3 = current_center - ray.origin;
    const a = vec.dot(ray.direction, ray.direction);
    const h = vec.dot(ray.direction, oc);
    const c = vec.dot(oc, oc) - self.radius * self.radius;

    const d = h * h - a * c;

    if (d < 0) {
        return null;
    }

    const sqrtd = std.math.sqrt(d);

    var root = (h - sqrtd) / a;

    if (!ray_t.surrounds(root)) {
        root = (h + sqrtd) / a;
        if (!ray_t.surrounds(root)) {
            return null;
        }
    }

    const p = ray.at(root);
    const outward_normal = (p - current_center) /
        @as(Vec3, @splat(self.radius));

    var rec: Hit = .init(p, outward_normal, root, ray, self.material);

    rec.u, rec.v = pointToUV(outward_normal);

    return rec;
}

fn pointToUV(p: Point3) struct { vec.Float, vec.Float } {
    const theta = std.math.acos(-p[1]); // 𝜃=arccos(−𝑦)
    const phi = std.math.atan2(-p[2], p[0]) + std.math.pi; // 𝜙=atan2(−𝑧,𝑥)+𝜋
    return .{
        phi / (2 * std.math.pi), // 𝑢=𝜙/2𝜋
        theta / std.math.pi, // 𝑣=𝜃/𝜋
    };
}

pub fn pdfValue(
    self: Self,
    world: World,
    comptime depth: u32,
    rand: anytype,
    origin: vec.Point3,
    direction: vec.Vec3,
) vec.Float {
    _ = self.hit(world, depth, rand, .init(origin, direction, 0), .{
        .min = 0.001,
        .max = std.math.inf(vec.Float),
    }) orelse return 0;

    const dir = self.center.at(0) - origin;
    const distance_squared = vec.dot(dir, dir);
    const radius_squared = self.radius * self.radius;
    // return uniform if less then radius ^ 2
    if (distance_squared < radius_squared) return 1.0 / (4.0 * std.math.pi);

    const cos_theta_max = @sqrt(1 - self.radius * self.radius / distance_squared);
    const solid_angle = 2 * std.math.pi * (1 - cos_theta_max);

    return 1 / solid_angle;
}

pub fn random(
    self: Self,
    _: World,
    comptime _: u32,
    rand: anytype,
    origin: vec.Point3,
) vec.Vec3 {
    const direction = self.center.at(0) - origin;
    const distance_squared = vec.dot(direction, direction);
    // return uniform if less then radius ^ 2
    if (distance_squared < self.radius * self.radius) return vec.randomUnit(rand);

    const onb: OrthonormalBasis = .init(direction);

    return onb.transform(self.randomToSphere(rand, distance_squared));
}

fn randomToSphere(self: Self, rand: anytype, distance_squared: vec.Float) vec.Vec3 {
    const r1 = rand.float(vec.Float);
    const r2 = rand.float(vec.Float);
    const z = 1 + r2 * (@sqrt(1 - self.radius * self.radius / distance_squared) - 1);

    const phi = 2 * std.math.pi * r1;
    const x = @cos(phi) * @sqrt(1 - z * z);
    const y = @sin(phi) * @sqrt(1 - z * z);

    return .{ x, y, z };
}
