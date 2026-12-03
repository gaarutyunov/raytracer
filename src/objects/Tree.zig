const std = @import("std");
const Object = @import("../object.zig").Object;
const List = @import("List.zig");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const vec = @import("../vec.zig");
const Material = @import("../material.zig").Material;
const World = @import("../World.zig");

const Self = @This();

pub const Options = struct {
    gpa: std.mem.Allocator,
    objects: []usize,
    all: []const Object,
};

const Node = union(enum) {
    objects: []usize,
    bbox: BoundingBox,
};

const max_depth = 64;

nodes: []Node,

pub fn init(options: Options) !Self {
    const objects = options.objects;
    const size = 2 * std.math.ceilPowerOfTwoAssert(usize, @max(objects.len, 2)) - 1;

    var self: Self = .{
        .nodes = try options.gpa.alloc(Node, size),
    };

    initTree(&self, objects, options.all, 0, 0);

    return self;
}

fn initTree(
    self: *Self,
    objects: []usize,
    all: []const Object,
    root: usize,
    depth: usize,
) void {
    if (objects.len == 0) return;

    var bbox: BoundingBox = .empty;
    for (objects) |i| {
        const object = all[i];
        bbox = .fromBoxes(bbox, object.boundingBox());
    }
    self.nodes[root] = .{ .bbox = bbox };
    const axis = bbox.longestAxis();

    const left_node_idx = 2 * root + 1;
    const right_node_idx = 2 * root + 2;

    if (depth == max_depth - 1) {
        const mid = objects.len / 2;
        self.nodes[left_node_idx] = .{ .objects = objects[0..mid] };
        self.nodes[right_node_idx] = .{ .objects = objects[mid..] };
        return;
    }

    if (objects.len == 1) {
        self.nodes[left_node_idx] = .{ .objects = objects[0..1] };
        self.nodes[right_node_idx] = .{ .objects = objects[0..1] };
    } else if (objects.len == 2) {
        self.nodes[left_node_idx] = .{ .objects = objects[0..1] };
        self.nodes[right_node_idx] = .{ .objects = objects[1..] };
    } else {
        std.sort.pdq(usize, objects, SortContext{
            .axis = axis,
            .all = all,
        }, compareTree);

        const mid = objects.len / 2;
        self.initTree(objects[0..mid], all, left_node_idx, depth + 1);

        self.initTree(objects[mid..], all, right_node_idx, depth + 1);
    }
}

const SortContext = struct {
    axis: u32,
    all: []const Object,
};

fn compareTree(ctx: SortContext, a: usize, b: usize) bool {
    const lhs = ctx.all[a];
    const rhs = ctx.all[b];
    const l_axis_interval = lhs.boundingBox().axisInterval(ctx.axis);
    const r_axis_interval = rhs.boundingBox().axisInterval(ctx.axis);

    return l_axis_interval.min < r_axis_interval.min;
}

pub fn boundingBox(self: Self) BoundingBox {
    return self.nodes[0].bbox;
}

const StackNode = struct { node: Node, idx: usize };

pub fn hit(
    self: Self,
    world: World,
    rand: std.Random,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    var buffer: [max_depth]StackNode = undefined;
    var stack: std.ArrayList(StackNode) = .initBuffer(&buffer);
    stack.appendAssumeCapacity(.{ .node = self.nodes[0], .idx = 0 });

    var closest = ray_t.max;
    var record: ?Hit = null;

    while (stack.pop()) |node| {
        switch (node.node) {
            .bbox => |b| {
                if (!b.hit(ray, .{ .min = ray_t.min, .max = closest })) continue;

                const left_node_idx = 2 * node.idx + 1;
                const right_node_idx = 2 * node.idx + 2;

                stack.appendAssumeCapacity(.{
                    .node = self.nodes[right_node_idx],
                    .idx = right_node_idx,
                });
                stack.appendAssumeCapacity(.{
                    .node = self.nodes[left_node_idx],
                    .idx = left_node_idx,
                });
            },
            .objects => |obj_ids| {
                for (obj_ids) |obj| {
                    if (world.hit(
                        obj,
                        rand,
                        ray,
                        .{ .min = ray_t.min, .max = closest },
                    )) |rec| {
                        closest = rec.t;
                        record = rec;
                    }
                }
            },
        }
    }

    return record;
}

pub fn deinit(self: Self, gpa: std.mem.Allocator) void {
    gpa.free(self.nodes);
}
