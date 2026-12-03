const Object = @import("../object.zig").Object;
const std = @import("std");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const World = @import("../World.zig");

const Self = @This();

pub const Options = struct {
    objects: []usize,
    all: []const Object,
};

objects: []usize,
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

pub fn hit(self: *const Self, world: World, rand: std.Random, ray: Ray, ray_t: Interval) ?Hit {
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
