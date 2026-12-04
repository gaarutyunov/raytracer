const std = @import("std");
const vec = @import("../vec.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const Plane = @import("Plane.zig");
const World = @import("../World.zig");

const Self = @This();

pub const Options = struct {
    q: vec.Point3,
    u: vec.Vec3,
    v: vec.Vec3,
    material: usize,
};

plane: Plane,

pub fn init(options: Options) !Self {
    return .{
        .plane = .init(
            options.q,
            options.u,
            options.v,
            options.material,
        ),
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.plane.boundingBox();
}

pub fn hit(self: Self, _: anytype, _: std.Random, ray: Ray, ray_t: Interval) ?Hit {
    var rec, const alpha, const beta =
        self.plane.hit(ray, ray_t) orelse return null;

    rec.u, rec.v = isInterior(alpha, beta) orelse return null;

    return rec;
}

pub fn pdfValue(
    self: Self,
    world: World,
    rand: std.Random,
    origin: vec.Point3,
    direction: vec.Vec3,
) f64 {
    const rec = self.hit(world, rand, .init(origin, direction, 0), .{
        .min = 0.001,
        .max = std.math.inf(f64),
    }) orelse return 0;

    const distance_squared = rec.t * rec.t * vec.dot(direction, direction);
    const cosine = @abs(vec.dot(direction, rec.normal) / vec.length(direction));

    return distance_squared / (cosine * self.plane.area());
}

pub fn random(self: Self, _: World, rand: std.Random, origin: vec.Point3) vec.Vec3 {
    const p = self.plane.q +
        @as(vec.Vec3, @splat(rand.float(f64))) * self.plane.u +
        @as(vec.Vec3, @splat(rand.float(f64))) * self.plane.v;

    return p - origin;
}

fn isInterior(a: f64, b: f64) ?struct { f64, f64 } {
    const interval: Interval = .{ .min = 0, .max = 1 };

    if (!interval.contains(a) or !interval.contains(b)) {
        return null;
    }

    return .{ a, b };
}
