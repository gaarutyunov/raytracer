const std = @import("std");
const BoundingBox = @import("../BoundingBox.zig");
const Ray = @import("../Ray.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const vec = @import("../vec.zig");
const World = @import("../World.zig");
const Object = World.Object;

const Self = @This();

pub const Options = struct {
    objects: []u32,
    all: []const Object,
    index_start: u32,
    node_start: u32,
    nodes: []Node,
};

pub const Node = union(enum) {
    leaf: struct { start: u32, len: u32 },
    bbox: BoundingBox,
};

const max_depth = 64;

bbox: BoundingBox,
node_start: u32,

pub fn nodeCount(objects: usize) u32 {
    return 2 * std.math.ceilPowerOfTwoAssert(u32, @intCast(@max(objects, 2))) - 1;
}

pub fn init(options: Options) Self {
    @memset(options.nodes, .{ .leaf = .{ .start = 0, .len = 0 } });

    const builder: TreeBuilder = .{
        .nodes = options.nodes,
        .all = options.all,
        .index_start = options.index_start,
    };
    builder.build(options.objects, 0, 0, 0);

    return .{
        .bbox = options.nodes[0].bbox,
        .node_start = options.node_start,
    };
}

const TreeBuilder = struct {
    nodes: []Node,
    all: []const Object,
    index_start: u32,

    fn leaf(self: TreeBuilder, offset: usize, len: usize) Node {
        return .{
            .leaf = .{
                .start = self.index_start + @as(u32, @intCast(offset)),
                .len = @intCast(len),
            },
        };
    }

    fn build(
        self: TreeBuilder,
        objects: []u32,
        offset: usize,
        root: u32,
        depth: u32,
    ) void {
        if (objects.len == 0) return;

        var bbox: BoundingBox = .empty;
        for (objects) |i| {
            bbox = .fromBoxes(bbox, self.all[i].boundingBox());
        }
        self.nodes[root] = .{ .bbox = bbox };

        const left = 2 * root + 1;
        const right = 2 * root + 2;
        const mid = objects.len / 2;

        if (depth == max_depth - 1) {
            self.nodes[left] = self.leaf(offset, mid);
            self.nodes[right] = self.leaf(offset + mid, objects.len - mid);
        } else if (objects.len == 1) {
            self.nodes[left] = self.leaf(offset, 1);
            self.nodes[right] = self.leaf(offset, 1);
        } else if (objects.len == 2) {
            self.nodes[left] = self.leaf(offset, 1);
            self.nodes[right] = self.leaf(offset + 1, 1);
        } else {
            std.sort.pdq(u32, objects, SortContext{
                .axis = bbox.longestAxis(),
                .all = self.all,
            }, compare);

            self.build(objects[0..mid], offset, left, depth + 1);
            self.build(objects[mid..], offset + mid, right, depth + 1);
        }
    }
};

const SortContext = struct {
    axis: u32,
    all: []const Object,
};

fn compare(ctx: SortContext, a: u32, b: u32) bool {
    const l = ctx.all[a].boundingBox().axisInterval(ctx.axis);
    const r = ctx.all[b].boundingBox().axisInterval(ctx.axis);
    return l.min < r.min;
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
    var stack: [max_depth + 1]u32 = undefined;
    var top: u32 = 0;
    stack[top] = 0;
    top += 1;

    var closest = ray_t.max;
    var record: ?Hit = null;

    while (top > 0) {
        top -= 1;
        const idx = stack[top];

        switch (world.get(.tree_node, self.node_start + idx).*) {
            .bbox => |b| {
                if (!b.hit(ray, .{ .min = ray_t.min, .max = closest })) continue;

                stack[top] = 2 * idx + 2;
                stack[top + 1] = 2 * idx + 1;
                top += 2;
            },
            .leaf => |l| {
                var i: u32 = 0;
                while (i < l.len) : (i += 1) {
                    if (world.hit(
                        world.get(.index, l.start + i).*,
                        depth + 1,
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
