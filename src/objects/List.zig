const std = @import("std");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const World = @import("../World.zig");
const vec = @import("../vec.zig");
const Object = World.Object;

const Self = @This();

pub const Options = struct {
    objects: []u32,
    all: []const Object,
};

bbox: BoundingBox,
min: u32,
max: u32,

pub fn init(options: Options) Self {
    var bbox: BoundingBox = .empty;

    for (options.objects) |i| {
        const obj = options.all[i];
        bbox = .fromBoxes(bbox, obj.boundingBox());
    }

    return .{
        .min = options.objects[0],
        .max = options.objects[options.objects.len - 1],
        .bbox = bbox,
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

pub fn hit(
    self: Self,
    world: World,
    comptime depth: u32,
    rand: anytype,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    var rec: ?Hit = null;
    var closest = ray_t.max;

    for (self.min..self.max + 1) |elem| {
        if (world.hit(
            @intCast(elem),
            depth + 1,
            rand,
            ray,
            .{ .min = ray_t.min, .max = closest },
        )) |r| {
            closest = r.t;
            rec = r;
        }
    }

    return rec;
}

pub fn pdfValue(
    self: Self,
    world: World,
    comptime depth: u32,
    rand: anytype,
    origin: vec.Point3,
    direction: vec.Vec3,
) vec.Float {
    const weight: vec.Float = 1.0 / @as(vec.Float, @floatFromInt(self.max - self.min + 1));
    var sum: vec.Float = 0.0;

    for (self.min..self.max + 1) |obj| {
        sum += weight * world.pdfValue(@intCast(obj), depth + 1, rand, origin, direction);
    }

    return sum;
}

pub fn random(
    self: Self,
    world: World,
    comptime depth: u32,
    rand: anytype,
    origin: vec.Point3,
) vec.Vec3 {
    const rand_i = self.min + rand.uintAtMost(u32, self.max);
    return world.random(rand_i, depth + 1, rand, origin);
}
