const std = @import("std");
const Object = @import("../object.zig").Object;
const vec = @import("../vec.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const BoundingBox = @import("../BoundingBox.zig");
const World = @import("../World.zig");

const Self = @This();

pub const Options = struct {
    object: usize,
    offset: vec.Vec3,
};

object: usize,
offset: vec.Vec3,
bbox: BoundingBox,

pub fn init(options: Options) Self {
    return .{
        .object = options.object,
        .offset = options.offset,
        .bbox = options.object.boundingBox().addOffset(options.offset),
    };
}

pub fn hit(self: Self, world: World, rand: std.Random, ray: Ray, ray_t: Interval) ?Hit {
    const offset_r: Ray = .init(ray.origin - self.offset, ray.direction, ray.time);

    var rec = world.hit(self.object, rand, offset_r, ray_t) orelse return null;

    rec.p += self.offset;

    return rec;
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}
