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
    r: f64,
    t: f64,
    material: usize,
};

plane: Plane,
r: f64,
t: f64,

pub fn init(options: Options) !Self {
    return .{
        .plane = .init(
            options.q,
            options.u,
            options.v,
            options.material,
        ),
        .r = options.r,
        .t = options.t,
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.plane.boundingBox();
}

pub fn hit(self: Self, _: anytype, _: std.Random, ray: Ray, ray_t: Interval) ?Hit {
    var rec, const alpha, const beta =
        self.plane.hit(ray, ray_t) orelse return null;

    rec.u, rec.v = self.isInterior(alpha, beta) orelse return null;

    return rec;
}

fn isInterior(self: Self, a: f64, b: f64) ?struct { f64, f64 } {
    const da = a - 0.5;
    const db = b - 0.5;

    const s = @sqrt(da * da + db * db);
    if (s < self.r and s > self.r - self.t) {
        return .{ a, b };
    }

    return null;
}
