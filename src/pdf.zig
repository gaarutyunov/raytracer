const std = @import("std");
const vec = @import("vec.zig");
const OrthonormalBasis = @import("OrthonormalBasis.zig");
const World = @import("World.zig");

pub const ProbDistribFn = union(enum) {
    sphere: struct {
        pub fn value(_: @This(), _: anytype, _: anytype, _: vec.Vec3) vec.Float {
            return 1.0 / (4.0 * std.math.pi);
        }

        pub fn generate(_: @This(), _: anytype, rand: anytype) vec.Vec3 {
            return vec.randomUnit(rand);
        }
    },
    cosine: struct {
        basis: OrthonormalBasis,

        pub fn value(self: @This(), _: anytype, _: anytype, direction: vec.Vec3) vec.Float {
            const cos_theta = vec.dot(vec.unit(direction), self.basis.axis[2]);
            return @max(0, cos_theta / std.math.pi);
        }

        pub fn generate(self: @This(), _: anytype, rand: anytype) vec.Vec3 {
            return self.basis.transform(vec.randomCosineDirection(rand));
        }
    },
    object: struct {
        object: u32,
        origin: vec.Point3,

        pub fn value(
            self: @This(),
            world: World,
            rand: anytype,
            direction: vec.Vec3,
        ) vec.Float {
            return world.pdfValue(self.object, rand, self.origin, direction);
        }

        pub fn generate(self: @This(), world: World, rand: anytype) vec.Vec3 {
            return world.random(self.object, rand, self.origin);
        }
    },

    pub fn value(self: ProbDistribFn, world: World, rand: anytype, direction: vec.Vec3) vec.Float {
        return switch (self) {
            inline else => |s| s.value(world, rand, direction),
        };
    }

    pub fn generate(self: ProbDistribFn, world: World, rand: anytype) vec.Vec3 {
        return switch (self) {
            inline else => |s| s.generate(world, rand),
        };
    }
};

pub const Mix = struct {
    p0: ProbDistribFn,
    p1: ProbDistribFn,

    pub fn value(
        self: @This(),
        world: World,
        rand: anytype,
        direction: vec.Vec3,
    ) vec.Float {
        return 0.5 * self.p0.value(world, rand, direction) +
            0.5 * self.p1.value(world, rand, direction);
    }

    pub fn generate(self: @This(), world: World, rand: anytype) vec.Vec3 {
        return if (rand.float(vec.Float) < 0.5)
            self.p0.generate(world, rand)
        else
            self.p1.generate(world, rand);
    }
};
