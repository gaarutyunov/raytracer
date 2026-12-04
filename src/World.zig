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
    box: @import("objects/Box.zig"),
    translate: @import("objects/Translate.zig"),
    rotate_y: @import("objects/RotateY.zig"),
    constant_medium: @import("objects/ConstantMedium.zig"),

    pub const init = UnionInit(Object).init;

    pub fn hit(
        self: Object,
        world: World,
        rand: std.Random,
        ray: Ray,
        ray_t: Interval,
    ) ?Hit {
        return switch (self) {
            inline else => |m| m.hit(world, rand, ray, ray_t),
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

root: usize,
root_light: usize,
objects: []const Object,
lights: []const Object,
materials: []const Material,
textures: []const Texture,
noises: []const Noise,

pub const Builder = struct {
    const Sizes = struct {
        objects: usize = 1000,
        lights: usize = 10,
        materials: usize = 1000,
        textures: usize = 1000,
        noises: usize = 10,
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

    pub fn addMany(
        self: *Builder,
        gpa: std.mem.Allocator,
        comptime entity: std.meta.Tag(Entity),
        n: usize,
    ) ![]usize {
        const prev_len = switch (entity) {
            .object => blk: {
                _ = try self.objects.addManyAsSlice(gpa, n);
                break :blk self.objects.items.len - n;
            },
            .light => blk: {
                _ = try self.lights.addManyAsSlice(gpa, n);
                break :blk self.lights.items.len - n;
            },
            .texture => blk: {
                _ = try self.textures.addManyAsSlice(gpa, n);
                break :blk self.textures.items.len - n;
            },
            .material => blk: {
                _ = try self.materials.addManyAsSlice(gpa, n);
                break :blk self.materials.items.len - n;
            },
            .noise => blk: {
                _ = try self.noises.addManyAsSlice(gpa, n);
                break :blk self.noises.items.len - n;
            },
        };
        var idx: []usize = try gpa.alloc(usize, n);
        for (0..n) |i| {
            idx[i] = prev_len + i;
        }
        return idx;
    }

    pub fn append(
        self: *Builder,
        gpa: std.mem.Allocator,
        comptime entity: std.meta.Tag(Entity),
        comptime kind: std.meta.Tag(@FieldType(Entity, @tagName(entity))),
        options: @FieldType(@FieldType(Entity, @tagName(entity)), @tagName(kind)).Options,
    ) !usize {
        const Payload = @FieldType(@FieldType(Entity, @tagName(entity)), @tagName(kind));
        const p = Payload.init(options);
        const v = if (@typeInfo(@TypeOf(p)) == .error_union) try p else p;
        const el = @unionInit(@FieldType(Entity, @tagName(entity)), @tagName(kind), v);

        return switch (entity) {
            .object => {
                try self.objects.append(gpa, el);
                return self.objects.items.len - 1;
            },
            .light => {
                try self.lights.append(gpa, el);
                return self.lights.items.len - 1;
            },
            .material => {
                try self.materials.append(gpa, el);
                return self.materials.items.len - 1;
            },
            .texture => {
                try self.textures.append(gpa, el);
                return self.textures.items.len - 1;
            },
            .noise => {
                try self.noises.append(gpa, el);
                return self.noises.items.len - 1;
            },
        };
    }

    pub fn build(
        self: *Builder,
        gpa: std.mem.Allocator,
        root: enum { tree, list },
        idx: []usize,
    ) !World {
        const root_object_idx = self.objects.items.len;
        const root_object = try self.objects.addOne(gpa);

        const objects = try self.objects.toOwnedSlice(gpa);
        const indexes = if (idx.len == 0) blk: {
            var idxs: []usize = try gpa.alloc(usize, objects.len - 1);
            for (0..objects.len - 1) |i| {
                idxs[i] = i;
            }
            break :blk idxs;
        } else idx;

        root_object.* = switch (root) {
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

        const root_light_idx = self.lights.items.len;
        const root_light = try self.lights.addOne(gpa);

        const lights = try self.lights.toOwnedSlice(gpa);

        root_light.* = try .init(.list, .{
            .objects = blk: {
                var idxs: []usize = try gpa.alloc(usize, lights.len - 1);
                for (0..lights.len - 1) |i| {
                    idxs[i] = i;
                }
                break :blk idxs;
            },
            .all = lights,
        });

        return .{
            .root = root_object_idx,
            .root_light = root_light_idx,
            .objects = objects,
            .lights = lights,
            .materials = try self.materials.toOwnedSlice(gpa),
            .textures = try self.textures.toOwnedSlice(gpa),
            .noises = try self.noises.toOwnedSlice(gpa),
        };
    }
};

pub fn hit(
    self: World,
    object_id: usize,
    rand: std.Random,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    return switch (self.objects[object_id]) {
        inline else => |m| m.hit(self, rand, ray, ray_t),
    };
}

pub fn pdfValue(
    self: World,
    light_id: usize,
    rand: std.Random,
    origin: vec.Point3,
    direction: vec.Vec3,
) f64 {
    return switch (self.lights[light_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "pdfValue"))
            m.pdfValue(self, rand, origin, direction)
        else
            0,
    };
}

pub fn random(
    self: World,
    light_id: usize,
    rand: std.Random,
    origin: vec.Point3,
) vec.Vec3 {
    return switch (self.lights[light_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "random"))
            m.random(self, rand, origin)
        else
            .{ 1, 0, 0 },
    };
}

pub fn boundingBox(self: World, object_id: usize) BoundingBox {
    return switch (self.objects[object_id]) {
        inline else => |m| m.boundingBox(),
    };
}

pub fn emit(
    self: World,
    material_id: usize,
    r_in: Ray,
    rec: Hit,
) vec.Color {
    return switch (self.materials[material_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "emit"))
            m.emit(self, r_in, rec)
        else
            @splat(0),
    };
}

pub fn scatter(
    self: World,
    material_id: usize,
    rand: std.Random,
    r_in: Ray,
    rec: Hit,
) ?Scatter {
    return switch (self.materials[material_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "scatter"))
            m.scatter(self, rand, r_in, rec)
        else
            null,
    };
}

pub fn scatteringPDF(
    self: World,
    material_id: usize,
    rand: std.Random,
    r_in: Ray,
    rec: Hit,
    scattered: Ray,
) f64 {
    return switch (self.materials[material_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "scatteringPDF"))
            m.scatteringPDF(self, rand, r_in, rec, scattered)
        else
            0,
    };
}

pub fn color(self: World, texture_id: usize, rec: Hit) vec.Color {
    return switch (self.textures[texture_id]) {
        inline else => |m| m.color(self, rec),
    };
}

pub fn generate(self: World, noise_id: usize, p: vec.Point3) f64 {
    return switch (self.noises[noise_id]) {
        inline else => |n| n.generate(p),
    };
}

pub fn turbulence(self: World, noise_id: usize, p: vec.Point3, comptime depth: usize) f64 {
    var accum: f64 = 0.0;
    var temp_p = p;
    var weight: f64 = 1.0;

    inline for (0..depth) |_| {
        accum += weight * self.generate(noise_id, p);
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
