const std = @import("std");
const Object = @import("../object.zig").Object;
const List = @import("List.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const vec = @import("../vec.zig");
const Material = @import("../material.zig").Material;

const Self = @This();

pub const Options = struct {
    gpa: std.mem.Allocator,
    objects: []Object,
};

left: *Object,
right: *Object,
bbox: BoundingBox,

pub fn init(options: Options) !Self {
    const gpa = options.gpa;
    var objects = options.objects;

    var bbox: BoundingBox = .empty;
    for (objects) |object| {
        bbox = .fromBoxes(bbox, object.boundingBox());
    }
    const axis = bbox.longestAxis();

    const left = try gpa.create(Object);
    const right = try gpa.create(Object);

    if (objects.len == 1) {
        left.* = objects[0];
        right.* = objects[0];
    } else if (objects.len == 2) {
        left.* = objects[0];
        right.* = objects[1];
    } else {
        std.sort.pdq(Object, objects, SortContext{ .axis = axis }, compareTree);
        const mid = objects.len / 2;
        left.* = .{
            .tree = try init(.{
                .gpa = gpa,
                .objects = objects[0..mid],
            }),
        };
        right.* = .{
            .tree = try init(.{
                .gpa = gpa,
                .objects = objects[mid..],
            }),
        };
    }

    return .{
        .left = left,
        .right = right,
        .bbox = bbox,
    };
}

const SortContext = struct {
    axis: u32,
};

fn compareTree(ctx: SortContext, lhs: Object, rhs: Object) bool {
    const l_axis_interval = lhs.boundingBox().axisInterval(ctx.axis);
    const r_axis_interval = rhs.boundingBox().axisInterval(ctx.axis);

    return l_axis_interval.min < r_axis_interval.min;
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.bbox;
}

pub fn hit(self: *const Self, rand: std.Random, ray: Ray, ray_t: Interval) ?Hit {
    if (!self.boundingBox().hit(ray, ray_t)) {
        return null;
    }

    var record: ?Hit = null;

    if (self.left.hit(rand, ray, ray_t)) |rec| record = rec;
    if (self.right.hit(rand, ray, .{
        .min = ray_t.min,
        .max = if (record) |rec| rec.t else ray_t.max,
    })) |rec| record = rec;

    return record;
}
