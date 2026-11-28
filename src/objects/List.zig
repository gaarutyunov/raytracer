const Object = @import("../object.zig").Object;
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");

const List = @This();

pub const Options = struct {
    objects: []const Object,
};

objects: []const Object,
bbox: BoundingBox = .empty,

pub fn init(options: Options) List {
    var bbox: BoundingBox = .empty;

    for (options.objects) |obj| {
        bbox = .fromBoxes(bbox, obj.boundingBox());
    }

    return .{ .objects = options.objects, .bbox = bbox };
}

pub fn boundingBox(self: List) BoundingBox {
    return self.bbox;
}

pub fn hit(self: List, ray: Ray, ray_t: Interval) ?Hit {
    var rec: ?Hit = null;
    var closest = ray_t.max;

    for (self.objects) |elem| {
        if (elem.hit(ray, .{ .min = ray_t.min, .max = closest })) |r| {
            closest = r.t;
            rec = r;
        }
    }

    return rec;
}
