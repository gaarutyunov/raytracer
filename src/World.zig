const std = @import("std");
const BoundingBox = @import("BoundingBox.zig");
const Ray = @import("Ray.zig");
const Interval = @import("Interval.zig");
const Hit = @import("Hit.zig");
const Scatter = @import("Scatter.zig");
const vec = @import("vec.zig");

const World = @This();

pub const Object = union(enum) {
    sphere: @import("objects/Sphere.zig"),
    quad: @import("objects/Quad.zig"),
    disk: @import("objects/Disk.zig"),
    ring: @import("objects/Ring.zig"),
    triangle: @import("objects/Triangle.zig"),
    list: @import("objects/List.zig"),
    tree: @import("objects/Tree.zig"),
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

pub const Material = union(enum) {
    lambertian: @import("materials/Lambertian.zig"),
    metal: @import("materials/Metal.zig"),
    dielectric: @import("materials/Dielectric.zig"),
    diffuse_light: @import("materials/DiffuseLight.zig"),
    isotropic: @import("materials/Isotropic.zig"),

    pub const init = UnionInit(Material).init;
};

pub const Texture = union(enum) {
    solid_color: @import("textures/SolidColor.zig"),
    checker: @import("textures/Checker.zig"),
    image: @import("textures/Image.zig"),
    noise: @import("textures/Noise.zig"),

    pub const init = UnionInit(Texture).init;
};

pub const Noise = union(enum) {
    perlin: @import("noises/Perlin.zig"),

    pub const init = UnionInit(Noise).init;
};

root: u32,
root_light: u32,
objects: []const Object,
lights: []const Object,
materials: []const Material,
textures: []const Texture,
noises: []const Noise,

pub const Builder = struct {
    const Sizes = struct {
        objects: u32 = 1000,
        lights: u32 = 10,
        materials: u32 = 1000,
        textures: u32 = 1000,
        noises: u32 = 10,
    };

    const Entity = union(enum) {
        object: Object,
        light: Object,
        material: Material,
        texture: Texture,
        noise: Noise,
    };

    objects: std.ArrayList(Object),
    lights: std.ArrayList(Object),
    materials: std.ArrayList(Material),
    textures: std.ArrayList(Texture),
    noises: std.ArrayList(Noise),

    pub fn init(gpa: std.mem.Allocator, sizes: Sizes) !Builder {
        return .{
            .objects = try .initCapacity(gpa, sizes.objects),
            .lights = try .initCapacity(gpa, sizes.lights),
            .materials = try .initCapacity(gpa, sizes.materials),
            .textures = try .initCapacity(gpa, sizes.textures),
            .noises = try .initCapacity(gpa, sizes.noises),
        };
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

        var objects = try gpa.alloc(u32, 6);
        _ = &objects;

        @memcpy(objects, &[_]u32{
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
        });

        return self.append(gpa, .object, .list, .{
            .all = self.objects.items,
            .objects = objects,
        });
    }

    pub fn append(
        self: *Builder,
        gpa: std.mem.Allocator,
        comptime entity: std.meta.Tag(Entity),
        comptime kind: std.meta.Tag(@FieldType(Entity, @tagName(entity))),
        options: @FieldType(@FieldType(Entity, @tagName(entity)), @tagName(kind)).Options,
    ) !u32 {
        const Payload = @FieldType(@FieldType(Entity, @tagName(entity)), @tagName(kind));
        const p = Payload.init(options);
        const v = if (@typeInfo(@TypeOf(p)) == .error_union) try p else p;
        const el = @unionInit(@FieldType(Entity, @tagName(entity)), @tagName(kind), v);

        return switch (entity) {
            .object => {
                try self.objects.append(gpa, el);
                return @intCast(self.objects.items.len - 1);
            },
            .light => {
                try self.lights.append(gpa, el);
                return @intCast(self.lights.items.len - 1);
            },
            .material => {
                try self.materials.append(gpa, el);
                return @intCast(self.materials.items.len - 1);
            },
            .texture => {
                try self.textures.append(gpa, el);
                return @intCast(self.textures.items.len - 1);
            },
            .noise => {
                try self.noises.append(gpa, el);
                return @intCast(self.noises.items.len - 1);
            },
        };
    }

    pub fn build(
        self: *Builder,
        gpa: std.mem.Allocator,
        root: enum { tree, list },
        idx: []u32,
    ) !World {
        var w: World = .{
            .root = undefined,
            .root_light = undefined,
            .lights = undefined,
            .objects = undefined,
            .materials = try self.materials.toOwnedSlice(gpa),
            .textures = try self.textures.toOwnedSlice(gpa),
            .noises = try self.noises.toOwnedSlice(gpa),
        };

        w.root, w.objects = blk: {
            const root_object_idx: u32 = @intCast(self.objects.items.len);
            _ = try self.objects.addOne(gpa);

            const objects = try self.objects.toOwnedSlice(gpa);
            const indexes = if (idx.len == 0) blk1: {
                var idxs: []u32 = try gpa.alloc(u32, objects.len - 1);
                for (0..objects.len - 1) |i| {
                    idxs[i] = @intCast(i);
                }
                break :blk1 idxs;
            } else idx;

            objects[root_object_idx] = switch (root) {
                .tree => try .init(.tree, .{
                    .gpa = gpa,
                    .objects = indexes,
                    .all = objects,
                }),
                .list => try .init(.list, .{
                    .objects = indexes,
                    .all = objects,
                }),
            };

            break :blk .{ root_object_idx, objects };
        };

        w.root_light, w.lights = blk: {
            if (self.lights.items.len == 0) {
                break :blk .{ 0, &.{} };
            }

            const root_light_idx: u32 = @intCast(self.lights.items.len);
            _ = try self.lights.addOne(gpa);

            const lights = try self.lights.toOwnedSlice(gpa);

            lights[root_light_idx] = try .init(.list, .{
                .objects = blk1: {
                    var idxs: []u32 = try gpa.alloc(u32, lights.len - 1);
                    for (0..lights.len - 1) |i| {
                        idxs[i] = @intCast(i);
                    }
                    break :blk1 idxs;
                },
                .all = lights,
            });

            break :blk .{ root_light_idx, lights };
        };

        return w;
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

    return switch (self.objects[object_id]) {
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

    return switch (self.lights[light_id]) {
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

    return switch (self.lights[light_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "random"))
            m.random(self, depth, rand, origin)
        else
            .{ 1, 0, 0 },
    };
}

pub fn boundingBox(self: World, object_id: u32) BoundingBox {
    return switch (self.objects[object_id]) {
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

    return switch (self.materials[material_id]) {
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

    return switch (self.materials[material_id]) {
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

    return switch (self.materials[material_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "scatteringPDF"))
            m.scatteringPDF(self, depth, rand, r_in, rec, scattered)
        else
            0,
    };
}

pub fn color(self: World, texture_id: u32, comptime depth: u32, rec: Hit) vec.Color {
    if (depth >= max_world_depth) return @splat(0);

    return switch (self.textures[texture_id]) {
        inline else => |m| m.color(self, depth, rec),
    };
}

pub fn generate(self: World, noise_id: u32, p: vec.Point3) vec.Float {
    return switch (self.noises[noise_id]) {
        inline else => |n| n.generate(p),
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
    gpa.free(self.objects);
    gpa.free(self.textures);
    gpa.free(self.materials);
    gpa.free(self.noises);
    gpa.free(self.lights);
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
