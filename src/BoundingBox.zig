const std = @import("std");
const Interval = @import("Interval.zig");
const vec = @import("vec.zig");
const Point3 = vec.Point3;
const Ray = @import("Ray.zig");

const Self = @This();

min: vec.Vec3,
max: vec.Vec3,

pub const empty: Self = .{
    .min = @splat(std.math.inf(vec.Float)),
    .max = @splat(-std.math.inf(vec.Float)),
};

pub fn fromPoints(a: Point3, b: Point3) Self {
    const pred = a <= b;
    const self: Self = .{
        .min = @select(vec.Float, pred, a, b),
        .max = @select(vec.Float, pred, b, a),
    };

    return self.addPadding();
}

pub fn fromBoxes(a: Self, b: Self) Self {
    const self: Self = .{
        .min = @select(vec.Float, a.min <= b.min, a.min, b.min),
        .max = @select(vec.Float, a.max >= b.max, a.max, b.max),
    };

    return self.addPadding();
}

fn addPadding(self: Self) Self {
    const delta: vec.Vec3 = @splat(0.001);
    const size = self.max - self.min;
    const pred = size < delta;

    return .{
        .min = @select(vec.Float, pred, self.min - delta, self.min),
        .max = @select(vec.Float, pred, self.max + delta, self.max),
    };
}

pub fn addOffset(self: Self, offset: vec.Vec3) Self {
    return .{
        .min = self.min + offset,
        .max = self.max + offset,
    };
}

pub fn hit(self: Self, ray: Ray, ray_t: Interval) bool {
    const t0 = (self.min - ray.origin) / ray.direction;
    const t1 = (self.max - ray.origin) / ray.direction;

    const t_near = @min(t0, t1);
    const t_far = @max(t0, t1);

    const enter = @max(@reduce(.Max, t_near), ray_t.min);
    const exit = @min(@reduce(.Min, t_far), ray_t.max);

    return enter < exit;
}

pub fn axisInterval(self: Self, axis: u32) Interval {
    const min: [3]vec.Float = self.min;
    const max: [3]vec.Float = self.max;

    return .{ .min = min[axis], .max = max[axis] };
}

pub fn longestAxis(self: Self) u32 {
    const size = self.max - self.min;
    const x = size[0];
    const y = size[1];
    const z = size[2];

    if (x > y) {
        return if (x > z) 0 else 2;
    }

    return if (y > z) 1 else 2;
}
