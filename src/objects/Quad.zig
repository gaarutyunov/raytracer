const std = @import("std");
const vec = @import("../vec.zig");
const Material = @import("../material.zig").Material;
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const Plane = @import("Plane.zig");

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

fn isInterior(a: f64, b: f64) ?struct { f64, f64 } {
    const interval: Interval = .{ .min = 0, .max = 1 };

    if (!interval.contains(a) or !interval.contains(b)) {
        return null;
    }

    return .{ a, b };
}
