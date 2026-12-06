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
    start: u32,
    objects: []const u32,
    all: []const Object,
};

bbox: BoundingBox,
start: u32,
len: u32,

pub fn init(options: Options) Self {
    var bbox: BoundingBox = .empty;

    for (options.objects) |i| {
        bbox = .fromBoxes(bbox, options.all[i].boundingBox());
    }

    return .{
        .bbox = bbox,
        .start = options.start,
        .len = @intCast(options.objects.len),
    };
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

fn object(self: Self, world: World, i: u32) u32 {
    return world.get(.index, self.start + i).*;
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

    var i: u32 = 0;
    while (i < self.len) : (i += 1) {
        if (world.hit(
            self.object(world, i),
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
    const weight: vec.Float = 1.0 / @as(vec.Float, @floatFromInt(self.len));
    var sum: vec.Float = 0.0;

    var i: u32 = 0;
    while (i < self.len) : (i += 1) {
        sum += weight * world.pdfValue(
            self.object(world, i),
            depth + 1,
            rand,
            origin,
            direction,
        );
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
    const i = rand.uintAtMost(u32, self.len - 1);
    return world.random(self.object(world, i), depth + 1, rand, origin);
}
