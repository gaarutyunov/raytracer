const std = @import("std");
const Interval = @import("Interval.zig");

pub const Float = switch (@import("config").float) {
    .f32 => f32,
    .f64 => f64,
};

pub const Vec3 = @Vector(3, Float);
pub const Point3 = Vec3;
pub const Color = Vec3;
const Mask = @Vector(3, i32);

pub fn length(u: Vec3) Float {
    return @sqrt(dot(u, u));
}

pub fn dot(u: Vec3, v: Vec3) Float {
    return @reduce(.Add, u * v);
}

pub fn cross(u: Vec3, v: Vec3) Vec3 {
    return @shuffle(Float, u, undefined, Mask{ 1, 2, 0 }) *
        @shuffle(Float, v, undefined, Mask{ 2, 0, 1 }) -
        @shuffle(Float, u, undefined, Mask{ 2, 0, 1 }) *
            @shuffle(Float, v, undefined, Mask{ 1, 2, 0 });
}

pub fn unit(u: Vec3) Vec3 {
    return u / @as(Vec3, @splat(length(u)));
}

pub fn reflect(u: Vec3, normal: Vec3) Vec3 {
    return u - @as(Vec3, @splat(2 * dot(u, normal))) * normal;
}

pub fn refract(u: Vec3, normal: Vec3, refraction_index: Float) Vec3 {
    const cos_theta: Vec3 = @splat(@min(dot(-u, normal), 1.0));
    const r_out_perp: Vec3 = @as(Vec3, @splat(refraction_index)) *
        (u + cos_theta * normal);
    const r_out_parallel: Vec3 = @as(Vec3, @splat(-@sqrt(@abs(1 - dot(r_out_perp, r_out_perp))))) * normal;

    return r_out_perp + r_out_parallel;
}

pub fn isNearZero(u: Vec3) bool {
    const s: Vec3 = @splat(std.math.floatEps(Float) * 8);

    return @reduce(.And, @abs(u) < s);
}

pub fn randomUnit(rand: anytype) Vec3 {
    while (true) {
        const p = randomRange(rand, -1, 1);
        const lensq = dot(p, p);
        if (std.math.floatMin(Float) < lensq and lensq <= 1) return p / @as(Vec3, @splat(@sqrt(lensq)));
    }
}

pub fn randomInUnitDisk(rand: anytype) Vec3 {
    while (true) {
        var v = randomRange(rand, -1, 1);
        v[2] = 0;
        if (dot(v, v) < 1) {
            return v;
        }
    }
}

pub fn randomOnHemisphere(rand: anytype, normal: Vec3) Vec3 {
    const on_unit_sphere = randomUnit(rand);
    if (dot(on_unit_sphere, normal) > 0.0) {
        return on_unit_sphere;
    }

    return -on_unit_sphere;
}

pub fn randomCosineDirection(rand: anytype) Vec3 {
    const r1 = rand.float(Float);
    const r2 = rand.float(Float);

    const phi = 2 * std.math.pi * r1;

    return .{
        @cos(phi) * @sqrt(r2),
        @sin(phi) * @sqrt(r2),
        @sqrt(1 - r2),
    };
}

pub fn random(rand: anytype) Vec3 {
    return .{ rand.float(Float), rand.float(Float), rand.float(Float) };
}

pub fn randomRange(rand: anytype, min: Float, max: Float) Vec3 {
    const minVec: Vec3 = @splat(min);
    const maxVec: Vec3 = @splat(max);

    return minVec + (maxVec - minVec) * random(rand);
}

const intensity: Interval = .{ .min = 0.000, .max = 0.999 };

pub fn write(c: Color, writer: *std.Io.Writer) !usize {
    const ir = @trunc(256 * intensity.clamp(linearToGamma(c[0])));
    const ig = @trunc(256 * intensity.clamp(linearToGamma(c[1])));
    const ib = @trunc(256 * intensity.clamp(linearToGamma(c[2])));
    var buffer: [64]u8 = undefined;

    return try writer.write(try std.mem.print(&buffer, "{d} {d} {d}\n", .{ ir, ig, ib }));
}

fn linearToGamma(linear: Float) Float {
    if (linear > 0) return @sqrt(linear);
    return 0;
}

pub fn degreesToRadians(degrees: i64) Float {
    return @as(Float, @floatFromInt(degrees)) * std.math.pi / 180.0;
}

test cross {
    const u: Vec3 = .{ 3, 5, -7 };
    const v: Vec3 = .{ 2, -6, 4 };

    const r = cross(u, v);

    try std.testing.expectEqual(.{ -22, -26, -28 }, r);
    try std.testing.expectEqual(0, dot(u, r));
    try std.testing.expectEqual(0, dot(v, r));
}
