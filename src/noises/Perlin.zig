const std = @import("std");
const vec = @import("../vec.zig");
const World = @import("../World.zig");

const Self = @This();

pub const point_count = 256;

pub const Table = struct {
    randvec: [point_count * 3]f32,
    perm: [point_count * 3]u32,

    pub fn init(rand: std.Random) Table {
        var t: Table = undefined;

        for (0..point_count) |i| {
            const v = vec.unit(vec.randomRange(rand, -1, 1));
            inline for (0..3) |j| t.randvec[i * 3 + j] = v[j];
        }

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

perm: u32, // [256 * 3]u32
randvec: u32, // [256 * 3]f32

pub const Options = struct {
    perm: u32,
    randvec: u32,
};

pub fn init(options: Options) @This() {
    return .{ .perm = options.perm, .randvec = options.randvec };
}

pub fn generate(self: @This(), world: World, p: vec.Point3) vec.Float {
    const perm_t = world.getRange(
        .u32data,
        self.perm,
        self.perm + point_count * 3,
    );
    const randvec_t = world.getRange(
        .f32data,
        self.randvec,
        self.randvec + point_count * 3,
    );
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

                const randvec: vec.Vec3 = blk: {
                    const idx: @Vector(3, u32) = blk1: {
                        var v: @Vector(3, i32) = @trunc(ijk + dijk);
                        v &= @splat(point_count - 1);

                        break :blk1 @intCast(v);
                    };

                    var rand_idx: u32 = 0;

                    inline for (0..3) |pi| {
                        rand_idx ^= perm_t[idx[pi] * 3 + pi];
                    }

                    break :blk randvec_t[rand_idx..][0..3].*;
                };

                accum += a * vec.dot(weight, randvec);
            }
        }
    }

    return accum;
}

test "generate" {
    const gpa = std.testing.allocator;
    var prng: std.Random.DefaultPrng = .init(std.testing.random_seed);
    const rand = prng.random();

    var builder: World.Builder = try .init(gpa, .{});

    const table: Table = .init(rand);

    const noise_id = try builder.append(gpa, .noise, .perlin, .{
        .perm = try builder.appendSlice(gpa, .u32data, &table.perm),
        .randvec = try builder.appendSlice(gpa, .f32data, &table.randvec),
    });

    const world = try builder.build(.{
        .gpa = gpa,
    });
    defer world.deinit(gpa);

    const p = world.generate(noise_id, .{ 2.5, -1, 3 });

    try std.testing.expectEqual(-0.081437066, p);
}
