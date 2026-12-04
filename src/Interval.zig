const std = @import("std");
const Float = @import("vec.zig").Float;

const Self = @This();

pub const empty: Self = .{ .min = std.math.inf(Float), .max = -std.math.inf(Float) };
pub const universe: Self = .{ .min = -std.math.inf(Float), .max = std.math.inf(Float) };

min: Float,
max: Float,

pub fn fromIntervals(a: Self, b: Self) Self {
    return .{
        .min = if (a.min <= b.min) a.min else b.min,
        .max = if (a.max >= b.max) a.max else b.max,
    };
}

pub fn size(self: Self) Float {
    return self.max - self.min;
}

pub fn contains(self: Self, x: Float) bool {
    return self.min <= x and x <= self.max;
}

pub fn surrounds(self: Self, x: Float) bool {
    return self.min < x and x < self.max;
}

pub fn clamp(self: Self, x: Float) Float {
    if (x < self.min) return self.min;
    if (x > self.max) return self.max;
    return x;
}

pub fn expand(self: Self, delta: Float) Self {
    const padding = delta / 2;

    return .{ .min = self.min - padding, .max = self.max + padding };
}

pub fn addOffset(self: Self, offset: Float) Self {
    return .{ .min = self.min + offset, .max = self.max + offset };
}
