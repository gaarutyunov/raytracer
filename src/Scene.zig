const std = @import("std");
const Camera = @import("Camera.zig");
const World = @import("World.zig");
const vec = @import("vec.zig");
const zigimg = @import("zigimg");

const Self = @This();

world: World,
camera: Camera,

pub fn init(world: World, camera: Camera) Self {
    return .{ .world = world, .camera = camera };
}

pub fn render(
    self: Self,
    gpa: std.mem.Allocator,
    io: std.Io,
    concurrency: usize,
    path: []const u8,
    pr: ?std.Progress.Node,
) !void {
    const pr1: std.Progress.Node = pr orelse std.Progress.start(io, .{
        .root_name = "raytracing",
        .estimated_total_items = self.camera.image_height,
    });
    defer pr1.end();

    const n_threads = if (concurrency == 0)
        try std.Thread.getCpuCount()
    else
        concurrency;

    var buffer = try gpa.alloc(u8, 4 * 1024 * 1024);
    _ = &buffer;

    var writer: std.Io.Writer = .fixed(buffer);
    _ = &writer;

    const written = try self.camera.render(
        gpa,
        io,
        pr1,
        &writer,
        self.world,
        n_threads,
    );

    const image: zigimg.Image = try .fromMemory(gpa, buffer[0..written]);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try image.writeToFilePath(
        gpa,
        io,
        path,
        &write_buffer,
        .{
            .png = .{},
        },
    );
}
