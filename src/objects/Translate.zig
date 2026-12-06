const std = @import("std");
const vec = @import("../vec.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const BoundingBox = @import("../BoundingBox.zig");
const World = @import("../World.zig");

const Self = @This();

pub const Options = struct {
    object: u32,
    offset: vec.Vec3,
    bbox: BoundingBox,
};

bbox: BoundingBox,
object: u32,
offset: vec.Vec3,

pub fn init(options: Options) Self {
    return .{
        .object = options.object,
        .offset = options.offset,
        .bbox = options.bbox.addOffset(options.offset),
    };
}

pub fn hit(
    self: Self,
    world: World,
    comptime depth: u32,
    rand: anytype,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    const offset_r: Ray = .init(ray.origin - self.offset, ray.direction, ray.time);

    var rec = world.hit(self.object, depth + 1, rand, offset_r, ray_t) orelse return null;

    rec.p += self.offset;

    return rec;
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}
