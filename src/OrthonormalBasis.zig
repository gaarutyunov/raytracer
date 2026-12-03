const std = @import("std");
const vec = @import("vec.zig");

const Self = @This();

axis: [3]vec.Vec3,

pub fn init(normal: vec.Vec3) Self {
    var basis: Self = .{ .axis = undefined };

    basis.axis[2] = vec.unit(normal);
    const a: vec.Vec3 = if (@abs(basis.axis[2][0]) > 0.9)
        .{ 0, 1, 0 }
    else
        .{ 1, 0, 0 };

    basis.axis[1] = vec.unit(vec.cross(basis.axis[2], a));
    basis.axis[0] = vec.cross(basis.axis[2], basis.axis[1]);

    return basis;
}

pub fn transform(self: Self, v: vec.Vec3) vec.Vec3 {
    const x: vec.Vec3 = @splat(v[0]);
    const y: vec.Vec3 = @splat(v[1]);
    const z: vec.Vec3 = @splat(v[2]);

    return x * self.axis[0] + y * self.axis[1] + z * self.axis[2];
}
