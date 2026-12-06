const vec = @import("../vec.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");

const Self = @This();

pub const Options = struct {
    q: vec.Point3,
    u: vec.Vec3,
    v: vec.Vec3,
    material: u32,
};

bbox: BoundingBox,
q: vec.Point3,
u: vec.Vec3,
v: vec.Vec3,
material: u32,

pub fn init(q: vec.Point3, u: vec.Vec3, v: vec.Vec3, material: u32) Self {
    return .{
        .q = q,
        .u = u,
        .v = v,
        .material = material,
        .bbox = .fromBoxes(
            .fromPoints(q, q + u + v),
            .fromPoints(q + u, q + v),
        ),
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

pub fn area(self: Self) vec.Float {
    return vec.length(vec.cross(self.u, self.v));
}

pub fn hit(self: *const Self, ray: Ray, ray_t: Interval) ?struct { Hit, vec.Float, vec.Float } {
    const n = vec.cross(self.u, self.v);
    const normal = vec.unit(n);
    const d = vec.dot(normal, self.q);
    const denom = vec.dot(normal, ray.direction);
    const w = n / @as(vec.Vec3, @splat(vec.dot(n, n)));

    // parallel to the plain
    if (@abs(denom) < 1e-8) return null;

    const t = (d - vec.dot(normal, ray.origin)) / denom;
    if (!ray_t.contains(t)) return null;

    const intersection = ray.at(t);
    const planar_hitpt_vector = intersection - self.q;
    const alpha = vec.dot(w, vec.cross(planar_hitpt_vector, self.v));
    const beta = vec.dot(w, vec.cross(self.u, planar_hitpt_vector));

    return .{ .init(intersection, normal, t, ray, self.material), alpha, beta };
}
