const vec = @import("vec.zig");
const Ray = @import("Ray.zig");

const Self = @This();

p: vec.Point3,
normal: vec.Vec3,
t: vec.Float,
front_face: bool,
mat: u32,
u: vec.Float = 0,
v: vec.Float = 0,

pub fn init(
    p: vec.Point3,
    outward_normal: vec.Vec3,
    t: vec.Float,
    ray: Ray,
    mat: u32,
) Self {
    const front_face = vec.dot(ray.direction, outward_normal) < 0;
    return .{
        .p = p,
        .t = t,
        .front_face = front_face,
        .normal = if (front_face) outward_normal else -outward_normal,
        .mat = mat,
    };
}
