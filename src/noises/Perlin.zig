const std = @import("std");
const vec = @import("../vec.zig");
const World = @import("../World.zig");

pub const point_count = 256;

pub const Table = extern struct {
    randvec: [point_count]vec.Vec3,
    perm: [point_count * 3]u32,

    pub fn init(rand: std.Random) Table {
        var t: Table = undefined;

        for (&t.randvec) |*v| v.* = vec.unit(vec.randomRange(rand, -1, 1));

        for (0..point_count) |i| {
            inline for (0..3) |j| t.perm[i * 3 + j] = @intCast(i);
        }

        var i: u32 = point_count - 1;
        while (i > 0) : (i -= 1) {
            inline for (0..3) |j| {
                const target = rand.uintAtMost(u32, i);
                std.mem.swap(u32, &t.perm[i * 3 + j], &t.perm[target * 3 + j]);
            }
        }

        return t;
    }
};

table: u32,

pub const Options = struct { table: u32 };

pub fn init(options: Options) @This() {
    return .{ .table = options.table };
}

pub fn generate(self: @This(), world: World, p: vec.Point3) vec.Float {
    const t = world.get(.perlin_table, self.table);
    const ijk = @floor(p);
    const uvw = p - ijk;

    var accum: vec.Float = 0.0;
    const uvw_h = blk: {
        const v2: vec.Vec3 = @splat(2);
        const v3: vec.Vec3 = @splat(3);
        break :blk uvw * uvw * (v3 - v2 * uvw);
    };

    inline for (0..2) |i| {
        inline for (0..2) |j| {
            inline for (0..2) |k| {
                const dijk: vec.Vec3 = .{
                    @floatFromInt(i),
                    @floatFromInt(j),
                    @floatFromInt(k),
                };

                const a = blk: {
                    const v1: vec.Vec3 = @splat(1);
                    break :blk @reduce(
                        .Mul,
                        uvw_h * dijk + (v1 - dijk) * (v1 - uvw_h),
                    );
                };

                const weight: vec.Vec3 = uvw - dijk;

                const randvec = blk: {
                    const idx: @Vector(3, u32) = blk1: {
                        var v: @Vector(3, i32) = @trunc(ijk + dijk);
                        v &= @splat(point_count - 1);

                        break :blk1 @intCast(v);
                    };

                    var rand_idx: u32 = 0;

                    inline for (0..3) |pi| {
                        rand_idx ^= t.perm[idx[pi] * 3 + pi];
                    }

                    break :blk t.randvec[rand_idx];
                };

                accum += a * vec.dot(weight, randvec);
            }
        }
    }

    return accum;
}
