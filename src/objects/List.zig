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

objects: []u32,
bbox: BoundingBox = .empty,

pub fn init(options: Options) Self {
    var bbox: BoundingBox = .empty;

    for (options.objects) |i| {
        const obj = options.all[i];
        bbox = .fromBoxes(bbox, obj.boundingBox());
    }

    return .{ .objects = options.objects, .bbox = bbox };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

pub fn hit(self: *const Self, world: World, rand: anytype, ray: Ray, ray_t: Interval) ?Hit {
    var rec: ?Hit = null;
    var closest = ray_t.max;

    for (self.objects) |elem| {
        if (world.hit(elem, rand, ray, .{ .min = ray_t.min, .max = closest })) |r| {
            closest = r.t;
            rec = r;
        }
    }

    return rec;
}

pub fn pdfValue(
    self: Self,
    world: World,
    rand: anytype,
    origin: vec.Point3,
    direction: vec.Vec3,
) vec.Float {
    const weight: vec.Float = 1.0 / @as(vec.Float, @floatFromInt(self.objects.len));
    var sum: vec.Float = 0.0;

    for (self.objects) |obj| {
        sum += weight * world.pdfValue(obj, rand, origin, direction);
    }

    return sum;
}

pub fn random(self: Self, world: World, rand: anytype, origin: vec.Point3) vec.Vec3 {
    const rand_i = rand.uintAtMost(u32, @intCast(self.objects.len - 1));
    return world.random(rand_i, rand, origin);
}
