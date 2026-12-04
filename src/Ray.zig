const vec = @import("vec.zig");
const Vec3 = vec.Vec3;
const Point3 = vec.Point3;

const Ray = @This();

origin: Point3,
direction: Vec3,
time: vec.Float,

pub fn init(origin: Point3, direction: Vec3, time: vec.Float) Ray {
    return .{
        .origin = origin,
        .direction = direction,
        .time = time,
    };
}

pub fn at(self: Ray, t: vec.Float) Point3 {
    return self.origin + @as(Vec3, @splat(t)) * self.direction;
}
