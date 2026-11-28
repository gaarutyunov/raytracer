const std = @import("std");

pub fn UnionInit(comptime Union: type) type {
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
