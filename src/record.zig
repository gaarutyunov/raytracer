const std = @import("std");
const vec = @import("vec.zig");

pub fn Record(comptime size: comptime_int) type {
    return extern struct {
        const Self = @This();

        data: [size + 1]vec.Float, // first float is the tag

        fn tag(self: Self) u32 {
            return @bitCast(self.data[0]);
        }

        fn wordCount(comptime T: type) comptime_int {
            return switch (@typeInfo(T)) {
                .float, .int => 1,
                .array => |a| a.len * wordCount(a.child),
                .vector => |v| v.len * wordCount(v.child),
                .@"struct" => |s| blk: {
                    var n = 0;
                    for (s.field_types) |F| n += wordCount(F);
                    break :blk n;
                },
                else => @compileError("unsupported type " ++ @typeName(T)),
            };
        }

        fn read(self: Self, comptime T: type, comptime at: comptime_int) T {
            return switch (@typeInfo(T)) {
                .float => self.data[at],
                .int => @bitCast(self.data[at]),
                .array => |a| blk: {
                    var out: T = undefined;
                    inline for (0..a.len) |i|
                        out[i] = read(self, a.child, at + i * wordCount(a.child));

                    break :blk out;
                },
                .vector => |v| blk: {
                    var out: T = undefined;
                    inline for (0..v.len) |i|
                        out[i] = read(self, v.child, at + i * wordCount(v.child));

                    break :blk out;
                },
                .@"struct" => |s| blk: {
                    var out: T = undefined;
                    comptime var offset = at;
                    inline for (s.field_names, s.field_types) |name, F| {
                        @field(out, name) = read(self, F, offset);
                        offset += wordCount(F);
                    }
                    break :blk out;
                },
                else => unreachable,
            };
        }

        fn write(self: *Self, comptime T: type, comptime at: comptime_int, value: T) void {
            switch (@typeInfo(T)) {
                .float => self.data[at] = value,
                .int => self.data[at] = @bitCast(value),
                .array => |a| inline for (0..a.len) |i|
                    self.write(a.child, at + i * wordCount(a.child), value[i]),
                .vector => |v| inline for (0..v.len) |i|
                    self.write(v.child, at + i * wordCount(v.child), value[i]),
                .@"struct" => |s| {
                    comptime var offset = at;
                    inline for (s.field_names, s.field_types) |name, F| {
                        self.write(F, offset, @field(value, name));
                        offset += wordCount(F);
                    }
                },
                else => unreachable,
            }
        }

        fn load(self: Self, comptime T: type) T {
            comptime std.debug.assert(wordCount(T) <= size);
            return self.read(T, 1); // ignore the tag
        }

        pub fn decode(self: Self, comptime U: type) ?U {
            const t = self.tag();
            inline for (@typeInfo(U).@"union".field_names, @typeInfo(U).@"union".field_types) |name, F| {
                if (t == @backingInt(@field(@typeInfo(U).@"union".tag_type.?, name))) {
                    return @unionInit(U, name, self.load(F));
                }
            }
            return null;
        }

        pub fn encode(comptime U: type, value: U) Self {
            var r: Self = .{ .data = @splat(0) };
            switch (value) {
                inline else => |data, t| {
                    comptime std.debug.assert(wordCount(@TypeOf(data)) <= size);
                    r.data[0] = @bitCast(@as(u32, @backingInt(t)));
                    r.write(@TypeOf(data), 1, data);
                },
            }
            return r;
        }
    };
}

test "Record.encode -> decode" {
    const BoundingBox = struct {
        min: vec.Vec3,
        max: vec.Vec3,
    };
    const Object = union(enum(u32)) {
        const Obj = @This();

        sphere: struct {
            const Self = @This();

            bbox: BoundingBox,
            radius: vec.Float,
            material: u32,

            pub fn area(self: Self) vec.Float {
                return self.radius * self.radius;
            }
        } = 1,
        quad: struct {
            const Self = @This();

            bbox: BoundingBox,
            q: vec.Vec3,
            a: vec.Vec3,
            b: vec.Vec3,
            material: u32,

            pub fn area(self: Self) vec.Float {
                return vec.length(self.a) * vec.length(self.b);
            }
        } = 2,

        pub fn area(self: Obj) vec.Float {
            return switch (self) {
                inline else => |obj| obj.area(),
            };
        }
    };

    var objects: []Object = try std.testing.allocator.alloc(Object, 2);
    defer std.testing.allocator.free(objects);

    objects[0] = .{
        .sphere = .{
            .bbox = .{ .min = @splat(1), .max = @splat(2) },
            .radius = 0.2,
            .material = 10,
        },
    };
    objects[1] = .{
        .quad = .{
            .bbox = .{ .min = @splat(0.6), .max = @splat(0.3) },
            .q = @splat(1.1),
            .a = @splat(1.7),
            .b = @splat(123),
            .material = 0,
        },
    };

    const ObjectRecord = Record(16);

    var records: []ObjectRecord = try std.testing.allocator.alloc(ObjectRecord, 2);
    defer std.testing.allocator.free(records);

    for (objects, 0..) |obj, i| {
        records[i] = .encode(Object, obj);
    }

    var decoded_objects: []Object = try std.testing.allocator.alloc(Object, 2);
    defer std.testing.allocator.free(decoded_objects);

    for (records, 0..) |rec, i| {
        decoded_objects[i] = rec.decode(Object).?;
    }

    try std.testing.expectEqualSlices(Object, objects, decoded_objects);

    for (objects, decoded_objects) |obj, dec| {
        try std.testing.expectEqual(obj.area(), dec.area());
    }
}
