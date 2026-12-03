const std = @import("std");
const vec = @import("vec.zig");
const OrthonormalBasis = @import("OrthonormalBasis.zig");

pub const ProbDistribFn = union(enum) {
    sphere: struct {
        pub fn value(_: @This(), _: vec.Vec3) f64 {
            return 1.0 / (4.0 * std.math.pi);
        }

        pub fn generate(_: @This(), rand: std.Random) vec.Vec3 {
            return vec.randomUnit(rand);
        }
    },
    cosine: struct {
        basis: OrthonormalBasis,

        pub fn value(self: @This(), direction: vec.Vec3) f64 {
            const cos_theta = vec.dot(vec.unit(direction), self.basis.axis[2]);
            return @max(0, cos_theta / std.math.pi);
        }

        pub fn generate(self: @This(), rand: std.Random) vec.Vec3 {
            return self.basis.transform(vec.randomCosineDirection(rand));
        }
    },

    pub fn value(self: ProbDistribFn, direction: vec.Vec3) f64 {
        return switch (self) {
            inline else => |s| s.value(direction),
        };
    }

    pub fn generate(self: ProbDistribFn, rand: std.Random) vec.Vec3 {
        return switch (self) {
            inline else => |s| s.generate(rand),
        };
    }
};
