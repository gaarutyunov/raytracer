const std = @import("std");
const Object = @import("object.zig").Object;
const Material = @import("material.zig").Material;
const Texture = @import("texture.zig").Texture;
const Noise = @import("noise.zig").Noise;
const BoundingBox = @import("BoundingBox.zig");
const Ray = @import("Ray.zig");
const Interval = @import("Interval.zig");
const Hit = @import("Hit.zig");
const vec = @import("vec.zig");

const Self = @This();

root: Object,
objects: []const Object,
materials: []const Material,
textures: []const Texture,
noises: []const Noise,

pub const Builder = struct {
    const Sizes = struct {
        objects: usize = 1000,
        materials: usize = 1000,
        textures: usize = 1000,
        noises: usize = 10,
    };

    const Entity = union(enum) {
        object: Object,
        material: Material,
        texture: Texture,
        noise: Noise,
    };

    objects: std.ArrayList(Object),
    materials: std.ArrayList(Material),
    textures: std.ArrayList(Texture),
    noises: std.ArrayList(Noise),

    pub fn init(gpa: std.mem.Allocator, sizes: Sizes) !Builder {
        return .{
            .objects = try .initCapacity(gpa, sizes.objects),
            .materials = try .initCapacity(gpa, sizes.materials),
            .textures = try .initCapacity(gpa, sizes.textures),
            .noises = try .initCapacity(gpa, sizes.noises),
        };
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

    pub fn build(self: *Builder, gpa: std.mem.Allocator, root: enum { tree, list }) !Self {
        const objects = try self.objects.toOwnedSlice(gpa);
        const idx = blk: {
            var idx: []usize = try gpa.alloc(usize, objects.len);
            for (0..objects.len) |i| {
                idx[i] = i;
            }
            break :blk idx;
        };

        return .{
            .objects = objects,
            .materials = try self.materials.toOwnedSlice(gpa),
            .textures = try self.textures.toOwnedSlice(gpa),
            .noises = try self.noises.toOwnedSlice(gpa),
            .root = switch (root) {
                .tree => try .init(.tree, .{
                    .gpa = gpa,
                    .objects = idx,
                    .all = objects,
                }),
                .list => try .init(.list, .{
                    .objects = idx,
                    .all = objects,
                }),
            },
        };
    }
};

pub fn hitAll(self: Self, rand: std.Random, ray: Ray, ray_t: Interval) ?Hit {
    return self.root.hit(self, rand, ray, ray_t);
}

pub fn hit(
    self: Self,
    object_id: usize,
    rand: std.Random,
    ray: Ray,
    ray_t: Interval,
) ?Hit {
    return switch (self.objects[object_id]) {
        inline else => |m| m.hit(self, rand, ray, ray_t),
    };
}

pub fn boundingBox(self: Self, object_id: usize) BoundingBox {
    return switch (self.objects[object_id]) {
        inline else => |m| m.boundingBox(),
    };
}

pub fn emit(
    self: Self,
    material_id: usize,
    r_in: Ray,
    rec: Hit,
) vec.Color {
    return switch (self.materials[material_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "emit"))
            m.emit(self, r_in, rec)
        else
            .{ 0, 0, 0 },
    };
}

pub fn scatter(
    self: Self,
    material_id: usize,
    rand: std.Random,
    r_in: Ray,
    rec: Hit,
) ?struct { Ray, vec.Color, f64 } {
    return switch (self.materials[material_id]) {
        inline else => |m| if (std.meta.hasFn(@TypeOf(m), "scatter"))
            m.scatter(self, rand, r_in, rec)
        else
            null,
    };
}

pub fn scatteringPDF(
    self: Self,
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

pub fn color(self: Self, texture_id: usize, rec: Hit) vec.Color {
    return switch (self.textures[texture_id]) {
        inline else => |m| m.color(self, rec),
    };
}

pub fn generate(self: Self, noise_id: usize, p: vec.Point3) f64 {
    return switch (self.noises[noise_id]) {
        inline else => |n| n.generate(p),
    };
}

pub fn turbulence(self: Self, noise_id: usize, p: vec.Point3, comptime depth: usize) f64 {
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

pub fn deinit(self: Self, gpa: std.mem.Allocator) void {
    gpa.free(self.objects);
    gpa.free(self.textures);
    gpa.free(self.materials);
    gpa.free(self.noises);
}
