const std = @import("std");
const zigimg = @import("zigimg");
const BoundingBox = @import("BoundingBox.zig");
const Ray = @import("Ray.zig");
const Interval = @import("Interval.zig");
const Hit = @import("Hit.zig");
const Scatter = @import("Scatter.zig");
const vec = @import("vec.zig");
pub const Perlin = @import("noises/Perlin.zig");
const List = @import("objects/List.zig");
const Tree = @import("objects/Tree.zig");

const World = @This();

pub const Object = union(enum(u32)) {
    sphere: @import("objects/Sphere.zig"),
    quad: @import("objects/Quad.zig"),
    disk: @import("objects/Disk.zig"),
    ring: @import("objects/Ring.zig"),
    triangle: @import("objects/Triangle.zig"),
    list: List,
    tree: Tree,
    translate: @import("objects/Translate.zig"),
    rotate_y: @import("objects/RotateY.zig"),
    constant_medium: @import("objects/ConstantMedium.zig"),

    pub const init = UnionInit(Object).init;

    pub fn hit(
        self: Object,
        world: World,
        comptime depth: u32,
        rand: anytype,
        ray: Ray,
        ray_t: Interval,
    ) ?Hit {
        return switch (self) {
            inline else => |m| m.hit(world, depth, rand, ray, ray_t),
        };
    }

    pub fn boundingBox(self: Object) BoundingBox {
        return switch (self) {
            inline else => |m| m.boundingBox(),
        };
    }
};

pub const Material = union(enum(u32)) {
    lambertian: @import("materials/Lambertian.zig"),
    metal: @import("materials/Metal.zig"),
    dielectric: @import("materials/Dielectric.zig"),
    diffuse_light: @import("materials/DiffuseLight.zig"),
    isotropic: @import("materials/Isotropic.zig"),

    pub const init = UnionInit(Material).init;
};

pub const Texture = union(enum(u32)) {
    solid_color: @import("textures/SolidColor.zig"),
    checker: @import("textures/Checker.zig"),
    image: @import("textures/Image.zig"),
    noise: @import("textures/Noise.zig"),

    pub const init = UnionInit(Texture).init;
};

pub const Noise = union(enum(u32)) {
    perlin: Perlin,

    pub const init = UnionInit(Noise).init;
};

const Entity = union(enum) {
    object: Object,
    light: Object,
    material: Material,
    texture: Texture,
    noise: Noise,
    index: u32,
    u32data: u32,
    f32data: f32,
    tree_node: Tree.Node,
};

pub const Kind = std.meta.Tag(Entity);

pub fn Element(comptime kind: Kind) type {
    return @FieldType(Entity, @tagName(kind));
}

fn Map(comptime U: type, comptime F: fn (type) type) type {
    const info = @typeInfo(U).@"union";
    var types: [info.field_types.len]type = undefined;
    for (&types, info.field_types) |*t, T| t.* = F(T);
    return @Struct(.auto, null, info.field_names, &types, &@splat(.{}));
}

fn ConstSlice(comptime T: type) type {
    return []const T;
}

fn ArrayList(comptime T: type) type {
    return std.ArrayList(T);
}

pub const Slices = Map(Entity, ConstSlice);
pub const Lists = Map(Entity, ArrayList);

root: u32,
root_light: u32,
data: union(enum(u32)) {
    cpu: Slices,
    gpu: void,
},

pub inline fn len(self: World, comptime kind: Kind) usize {
    return switch (self.data) {
        .cpu => |data| @field(data, @tagName(kind)).len,
        .gpu => unreachable,
    };
}

pub inline fn get(self: World, comptime kind: Kind, id: u32) Element(kind) {
    return switch (self.data) {
        .cpu => |data| @field(data, @tagName(kind))[id],
        .gpu => unreachable,
    };
}

pub inline fn getRange(self: World, comptime kind: Kind, from: u32, to: u32) []const Element(kind) {
    return switch (self.data) {
        .cpu => |data| @field(data, @tagName(kind))[from..to],
        .gpu => unreachable,
    };
}

pub const Builder = struct {
    pub const Sizes = std.enums.EnumFieldStruct(Kind, ?u32, @as(?u32, null));

    fn defaultSize(kind: Kind) u32 {
        return switch (kind) {
            .light, .noise => 10,
            .object, .material, .texture, .index, .tree_node => 1000,
            .f32data, .u32data => 10000,
        };
    }

    lists: Lists,

    pub fn init(gpa: std.mem.Allocator, sizes: Sizes) !Builder {
        var self: Builder = undefined;
        inline for (comptime std.enums.values(Kind)) |kind| {
            @field(self.lists, @tagName(kind)) =
                try .initCapacity(gpa, @field(sizes, @tagName(kind)) orelse
                    defaultSize(kind));
        }
        return self;
    }

    pub fn list(self: *Builder, comptime kind: Kind) *std.ArrayList(Element(kind)) {
        return &@field(self.lists, @tagName(kind));
    }

    pub fn get(self: *Builder, comptime kind: Kind, id: u32) Element(kind) {
        return self.list(kind).items[id];
    }

    pub fn append(
        self: *Builder,
        gpa: std.mem.Allocator,
        comptime kind: Kind,
        comptime tag: std.meta.Tag(Element(kind)),
        options: @FieldType(Element(kind), @tagName(tag)).Options,
    ) !u32 {
        return self.appendValue(gpa, kind, try Element(kind).init(tag, options));
    }

    pub fn appendValue(
        self: *Builder,
        gpa: std.mem.Allocator,
        comptime kind: Kind,
        value: Element(kind),
    ) !u32 {
        const l = self.list(kind);
        try l.append(gpa, value);
        return @intCast(l.items.len - 1);
    }

    pub fn appendSlice(
        self: *Builder,
        gpa: std.mem.Allocator,
        comptime kind: Kind,
        objects: []const Element(kind),
    ) !u32 {
        const l = self.list(kind);
        const start: u32 = @intCast(l.items.len);

        try l.appendSlice(gpa, objects);

        return start;
    }

    pub fn appendBox(
        self: *Builder,
        gpa: std.mem.Allocator,
        a: vec.Point3,
        b: vec.Point3,
        material: u32,
    ) !u32 {
        const min = @min(a, b);
        const max = @max(a, b);

        const d = max - min;
        const dx: vec.Vec3 = .{ d[0], 0, 0 };
        const dy: vec.Vec3 = .{ 0, d[1], 0 };
        const dz: vec.Vec3 = .{ 0, 0, d[2] };

        const objects = [_]u32{
            try self.append(gpa, .object, .quad, .{
                .q = .{ min[0], min[1], max[2] },
                .u = dx,
                .v = dy,
                .material = material,
            }), // front
            try self.append(gpa, .object, .quad, .{
                .q = .{ max[0], min[1], max[2] },
                .u = -dz,
                .v = dy,
                .material = material,
            }), // right
            try self.append(gpa, .object, .quad, .{
                .q = .{ max[0], min[1], min[2] },
                .u = -dx,
                .v = dy,
                .material = material,
            }), // back
            try self.append(gpa, .object, .quad, .{
                .q = .{ min[0], min[1], min[2] },
                .u = dz,
                .v = dy,
                .material = material,
            }), // left
            try self.append(gpa, .object, .quad, .{
                .q = .{ min[0], max[1], max[2] },
                .u = dx,
                .v = -dz,
                .material = material,
            }), // top
            try self.append(gpa, .object, .quad, .{
                .q = .{ min[0], min[1], min[2] },
                .u = dx,
                .v = dz,
                .material = material,
            }), // bottom
        };

        return self.appendList(gpa, .object, &objects);
    }

    const Image = struct {
        width: u32,
        height: u32,
        data: u32,
    };

    pub fn appendImage(
        self: *Builder,
        gpa: std.mem.Allocator,
        data: []const u8, // file bytes not path
    ) !Image {
        var image: zigimg.Image = try .fromMemory(gpa, data);
        defer image.deinit(gpa);

        return switch (image.pixels) {
            .rgb24 => |pixels| blk: {
                var image_data: []f32 = try gpa.alloc(f32, image.width * image.height * 3);
                defer gpa.free(image_data);
                for (pixels, 0..) |pixel, i| {
                    const c = pixel.to.color(zigimg.color.Colorf32);
                    image_data[i * 3] = c.r;
                    image_data[i * 3 + 1] = c.g;
                    image_data[i * 3 + 2] = c.b;
                }
                break :blk .{
                    .data = try self.appendSlice(gpa, .f32data, image_data),
                    .width = @intCast(image.width),
                    .height = @intCast(image.height),
                };
            },
            else => error.UnsupportedFormat,
        };
    }

    pub fn appendList(
        self: *Builder,
        gpa: std.mem.Allocator,
        comptime kind: Kind,
        objects: []const u32,
    ) !u32 {
        const start: u32 = @intCast(self.lists.index.items.len);
        try self.lists.index.appendSlice(gpa, objects);

        return self.appendValue(gpa, kind, .{
            .list = .init(.{
                .start = start,
                .objects = objects,
                .all = self.list(kind).items,
            }),
        });
    }

    pub fn appendTree(self: *Builder, gpa: std.mem.Allocator, objects: []u32) !u32 {
        const node_start: u32 = @intCast(self.lists.tree_node.items.len);
        const nodes = try self.lists.tree_node.addManyAsSlice(
            gpa,
            Tree.nodeCount(objects.len),
        );

        const tree: Tree = .init(.{
            .objects = objects,
            .all = self.lists.object.items,
            .index_start = @intCast(self.lists.index.items.len),
            .node_start = node_start,
            .nodes = nodes,
        });
        try self.lists.index.appendSlice(gpa, objects);

        return self.appendValue(gpa, .object, .{ .tree = tree });
    }

    const Options = struct {
        gpa: std.mem.Allocator,
        comptime device: std.meta.Tag(@FieldType(World, "data")) = .cpu,
        root_kind: enum { list, tree } = .list,
        root_objects: []u32 = &.{},
    };

    pub fn build(self: *Builder, options: Options) !World {
        const gpa = options.gpa;
        const device = options.device;
        const root_kind = options.root_kind;
        const root_objects = options.root_objects;

        var root_light: u32 = 0;

        const object_indexes = if (root_objects.len == 0)
            try allIndexes(gpa, self.lists.object.items.len)
        else
            root_objects;
        const root = switch (root_kind) {
            .tree => try self.appendTree(gpa, object_indexes),
            .list => try self.appendList(gpa, .object, object_indexes),
        };
        gpa.free(object_indexes);

        if (self.lists.light.items.len > 0) {
            const indexes = try allIndexes(gpa, self.lists.light.items.len);
            root_light = try self.appendList(gpa, .light, indexes);
            gpa.free(indexes);
        }

        return .{
            .root_light = root_light,
            .root = root,
            .data = switch (device) {
                .cpu => blk: {
                    var data: Slices = undefined;
                    inline for (comptime std.enums.values(Kind)) |kind| {
                        @field(data, @tagName(kind)) = try self.list(kind).toOwnedSlice(gpa);
                    }

                    break :blk @unionInit(@FieldType(World, "data"), @tagName(device), data);
                },
                .gpu => unreachable,
            },
        };
    }

    fn allIndexes(gpa: std.mem.Allocator, length: usize) ![]u32 {
        const idxs = try gpa.alloc(u32, length);
        for (idxs, 0..) |*v, i| v.* = @intCast(i);
        return idxs;
    }
};

// a hack for GPU to work with recursive calls
// each comptime param actually creates a separate function
// therefore vulkan thinks they are different
// max value is needed to cap possible values becuase uncapped version never compiles
const max_world_depth = 8;

pub fn hit(
    self: World,
    object_id: u32,
    comptime depth: u32,
    rand: anytype,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    if (depth >= max_world_depth) return null;

    return switch (self.get(.object, object_id)) {
        inline else => |m| m.hit(self, depth, rand, ray, ray_t),
    };
}

pub fn pdfValue(
    self: World,
    light_id: u32,
    comptime depth: u32,
    rand: anytype,
    origin: vec.Point3,
    direction: vec.Vec3,
) vec.Float {
    if (depth >= max_world_depth) return 0;

    return switch (self.get(.light, light_id)) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "pdfValue"))
            m.pdfValue(self, depth, rand, origin, direction)
        else
            0,
    };
}

pub fn random(
    self: World,
    light_id: u32,
    comptime depth: u32,
    rand: anytype,
    origin: vec.Point3,
) vec.Vec3 {
    if (depth >= max_world_depth) return .{ 1, 0, 0 };

    return switch (self.get(.light, light_id)) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "random"))
            m.random(self, depth, rand, origin)
        else
            .{ 1, 0, 0 },
    };
}

pub fn boundingBox(self: World, object_id: u32) BoundingBox {
    return switch (self.get(.object, object_id)) {
        inline else => |m| m.boundingBox(),
    };
}

pub fn emit(
    self: World,
    material_id: u32,
    comptime depth: u32,
    r_in: Ray,
    rec: Hit,
) vec.Color {
    if (depth >= max_world_depth) return @splat(0);

    return switch (self.get(.material, material_id)) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "emit"))
            m.emit(self, depth, r_in, rec)
        else
            @splat(0),
    };
}

pub fn scatter(
    self: World,
    material_id: u32,
    comptime depth: u32,
    rand: anytype,
    r_in: Ray,
    rec: Hit,
) ?Scatter {
    if (depth >= max_world_depth) return null;

    return switch (self.get(.material, material_id)) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "scatter"))
            m.scatter(self, depth, rand, r_in, rec)
        else
            null,
    };
}

pub fn scatteringPDF(
    self: World,
    material_id: u32,
    comptime depth: u32,
    rand: anytype,
    r_in: Ray,
    rec: Hit,
    scattered: Ray,
) vec.Float {
    if (depth >= max_world_depth) return 0;

    return switch (self.get(.material, material_id)) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "scatteringPDF"))
            m.scatteringPDF(self, depth, rand, r_in, rec, scattered)
        else
            0,
    };
}

pub fn color(self: World, texture_id: u32, comptime depth: u32, rec: Hit) vec.Color {
    if (depth >= max_world_depth) return @splat(0);

    return switch (self.get(.texture, texture_id)) {
        inline else => |m| m.color(self, depth, rec),
    };
}

pub fn generate(self: World, noise_id: u32, p: vec.Point3) vec.Float {
    return switch (self.get(.noise, noise_id)) {
        inline else => |n| n.generate(self, p),
    };
}

pub fn turbulence(self: World, noise_id: u32, p: vec.Point3, comptime depth: u32) vec.Float {
    var accum: vec.Float = 0.0;
    var temp_p = p;
    var weight: vec.Float = 1.0;

    inline for (0..depth) |_| {
        accum += weight * self.generate(noise_id, temp_p);
        weight *= 0.5;
        temp_p *= @as(vec.Vec3, @splat(2));
    }

    return @abs(accum);
}

pub fn deinit(self: World, gpa: std.mem.Allocator) void {
    inline for (comptime std.enums.values(Kind)) |kind| {
        switch (self.data) {
            .cpu => |data| gpa.free(@field(data, @tagName(kind))),
            .gpu => unreachable,
        }
    }
}

fn UnionInit(comptime Union: type) type {
    return struct {
        pub fn init(
            comptime kind: std.meta.Tag(Union),
            options: @FieldType(Union, @tagName(kind)).Options,
        ) !Union {
            const Payload = @FieldType(Union, @tagName(kind));
            const p = Payload.init(options);
            const v = if (@typeInfo(@TypeOf(p)) == .error_union) try p else p;
            return @unionInit(Union, @tagName(kind), v);
        }
    };
}

test "build" {
    const gpa = std.testing.allocator;

    var builder: Builder = try .init(gpa, .{});

    const object_id = try builder.append(gpa, .object, .sphere, .{
        .static = .{
            .center = .{ 0, 1, 0 },
            .radius = 1.0,
            .material = try builder.append(gpa, .material, .dielectric, .{
                .refraction_index = 1.5,
            }),
        },
    });

    const world = try builder.build(.{
        .gpa = gpa,
    });
    defer world.deinit(gpa);

    try std.testing.expectEqual(2, world.len(.object));
    try std.testing.expectEqual(1, world.len(.material));

    try std.testing.expectEqual(vec.Point3{ 0, 1, 0 }, world.get(.object, object_id).sphere.center.origin);
}
