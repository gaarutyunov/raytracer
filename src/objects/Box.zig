const std = @import("std");
const Object = @import("../object.zig").Object;
const List = @import("List.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const vec = @import("../vec.zig");
const Material = @import("../material.zig").Material;

sides: List,

pub const Options = struct {
    gpa: std.mem.Allocator,
    a: vec.Point3,
    b: vec.Point3,
    material: Material,
};

pub fn init(options: Options) !@This() {
    const a = options.a;
    const b = options.b;
    const min = @min(a, b);
    const max = @max(a, b);

    const d = max - min;
    const zeros: vec.Vec3 = .{ 0, 0, 0 };
    const dx = @shuffle(f64, d, zeros, [_]i32{ 0, -1, -1 });
    const dy = @shuffle(f64, d, zeros, [_]i32{ 1, -1, -1 });
    const dz = @shuffle(f64, d, zeros, [_]i32{ 2, -1, -1 });

    return .{
        .sides = .init(.{
            .objects = &.{
                try .init(.quad, .{
                    .q = .{ min[0], min[1], max[2] },
                    .u = dx,
                    .v = dy,
                    .material = options.material,
                }), // front
                try .init(.quad, .{
                    .q = .{ max[0], min[1], max[2] },
                    .u = -dz,
                    .v = dy,
                    .material = options.material,
                }), // right
                try .init(.quad, .{
                    .q = .{ max[0], min[1], min[2] },
                    .u = -dx,
                    .v = dy,
                    .material = options.material,
                }), // back
                try .init(.quad, .{
                    .q = .{ min[0], min[1], min[2] },
                    .u = dz,
                    .v = dy,
                    .material = options.material,
                }), // left
                try .init(.quad, .{
                    .q = .{ min[0], max[1], max[2] },
                    .u = dx,
                    .v = -dz,
                    .material = options.material,
                }), // top
                try .init(.quad, .{
                    .q = .{ min[0], min[1], min[2] },
                    .u = dx,
                    .v = dz,
                    .material = options.material,
                }), // bottom
            },
        }),
    };
}

pub fn hit(self: @This(), ray: Ray, ray_t: Interval) ?Hit {
    return self.sides.hit(ray, ray_t);
}

pub fn boundingBox(self: @This()) BoundingBox {
    return self.sides.boundingBox();
}
