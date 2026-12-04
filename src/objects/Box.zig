const std = @import("std");
const List = @import("List.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const vec = @import("../vec.zig");
const World = @import("../World.zig");

sides: List,

pub const Options = struct {
    objects: []usize,
    all: []World.Object,
    a: vec.Point3,
    b: vec.Point3,
    material: usize,
};

pub fn init(options: Options) !@This() {
    const a = options.a;
    const b = options.b;
    const min = @min(a, b);
    const max = @max(a, b);

    const d = max - min;
    const dx: vec.Vec3 = .{ d[0], 0, 0 };
    const dy: vec.Vec3 = .{ 0, d[1], 0 };
    const dz: vec.Vec3 = .{ 0, 0, d[2] };

    const objects: [6]World.Object = .{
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

    };

    const first_idx = options.objects[0];
    const last_idx = options.objects[options.objects.len - 1];

    @memcpy(options.all[first_idx .. last_idx + 1], &objects);

    return .{
        .sides = .init(.{
            .objects = options.objects,
            .all = options.all,
        }),
    };
}

pub fn hit(self: @This(), world: World, rand: std.Random, ray: Ray, ray_t: Interval) ?Hit {
    return self.sides.hit(world, rand, ray, ray_t);
}

pub fn boundingBox(self: @This()) BoundingBox {
    return self.sides.boundingBox();
}
