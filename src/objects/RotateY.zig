const std = @import("std");
const vec = @import("../vec.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const BoundingBox = @import("../BoundingBox.zig");
const degreesToRadians = @import("../utils.zig").degreesToRadians;
const World = @import("../World.zig");

const Self = @This();

pub const Options = struct {
    object: usize,
    bbox: BoundingBox,
    angle: i32,
};

const Vec1 = @Vector(1, f64);
const Vec4 = @Vector(4, f64);
const Vec6 = @Vector(6, f64);

object: usize,
cos_theta: f64,
sin_theta: f64,
bbox: BoundingBox,

pub fn init(options: Options) Self {
    const radians = degreesToRadians(options.angle);
    const cos_theta = @cos(radians);
    const sin_theta = @sin(radians);
    const bbox = options.bbox;

    var min: vec.Point3 = @splat(std.math.inf(f64));
    var max: vec.Point3 = @splat(-std.math.inf(f64));

    inline for (0..2) |i| {
        inline for (0..2) |j| {
            inline for (0..2) |k| {
                const tester = blk: {
                    const ijk: vec.Vec3 = .{ i, j, k };
                    const max_: vec.Vec3 = .{ bbox.x.max, bbox.y.max, bbox.z.max };
                    const min_: vec.Vec3 = .{ bbox.x.min, bbox.y.min, bbox.z.min };
                    const one: vec.Vec3 = @splat(1);

                    const xyz = ijk * max_ + (one - ijk) * min_;

                    const multipliers: Vec6 = .{
                        cos_theta,
                        sin_theta,
                        -cos_theta,
                        -sin_theta,
                        0,
                        1,
                    };

                    const a = @shuffle(f64, multipliers, undefined, [_]i32{ 0, 5, 3 });
                    const b = @shuffle(f64, multipliers, undefined, [_]i32{ 1, 4, 0 });

                    break :blk a * @shuffle(f64, xyz, undefined, [_]i32{ 0, 1, 0 }) +
                        b * @shuffle(f64, xyz, undefined, [_]i32{ 2, 1, 2 });
                };

                min = @min(min, tester);
                max = @max(max, tester);
            }
        }
    }

    return .{
        .object = options.object,
        .cos_theta = cos_theta,
        .sin_theta = sin_theta,
        .bbox = .fromPoints(min, max),
    };
}

pub fn hit(self: Self, world: World, rand: std.Random, ray: Ray, ray_t: Interval) ?Hit {
    const multipliers: Vec6 = .{
        self.cos_theta,
        self.sin_theta,
        -self.cos_theta,
        -self.sin_theta,
        0,
        1,
    };

    const rotated_ray: Ray = blk: {
        const a: Vec6 = @shuffle(f64, multipliers, undefined, [_]i32{ 0, 5, 1, 0, 5, 1 });
        const c: Vec6 = @shuffle(f64, multipliers, undefined, [_]i32{ 3, 4, 0, 3, 4, 0 });
        const b = ray.origin ++ ray.direction;
        const d = a * @shuffle(f64, b, undefined, [_]i32{ 0, 1, 0, 3, 4, 3 }) +
            c * @shuffle(f64, b, undefined, [_]i32{ 2, 1, 2, 5, 4, 5 });
        const da: [6]f64 = d;

        break :blk .init(da[0..3].*, da[3..].*, ray.time);
    };

    var rec = world.hit(self.object, rand, rotated_ray, ray_t) orelse return null;

    rec.p, rec.normal = blk: {
        const a: Vec6 = @shuffle(f64, multipliers, undefined, [_]i32{ 0, 5, 3, 0, 5, 3 });
        const c: Vec6 = @shuffle(f64, multipliers, undefined, [_]i32{ 1, 4, 0, 1, 4, 0 });
        const b = rec.p ++ rec.normal;
        const d = a * @shuffle(f64, b, undefined, [_]i32{ 0, 1, 0, 3, 4, 3 }) +
            c * @shuffle(f64, b, undefined, [_]i32{ 2, 1, 2, 5, 4, 5 });
        const da: [6]f64 = d;

        break :blk .{ da[0..3].*, da[3..].* };
    };

    return rec;
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

test "vec destructuring" {
    const c: Vec6 = Vec6{ 0, 1, 2, 3, 4, 5 };
    const cs: [6]f64 = c;
    const a: vec.Vec3 = cs[0..3].*;
    const b: vec.Vec3 = cs[3..].*;
    try std.testing.expectEqual(vec.Vec3{ 0, 1, 2 }, a);
    try std.testing.expectEqual(vec.Vec3{ 3, 4, 5 }, b);
}
