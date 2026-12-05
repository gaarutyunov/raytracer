const std = @import("std");
const zigimg = @import("zigimg");
const Ray = @import("Ray.zig");
const vec = @import("vec.zig");
const Interval = @import("Interval.zig");
const Hit = @import("Hit.zig");
const World = @import("World.zig");
const pdf = @import("pdf.zig");
const Sampler = @import("Sampler.zig");
const ProbDistribFn = pdf.ProbDistribFn;
const Vec3 = vec.Vec3;
const Point3 = vec.Point3;
const Color = vec.Color;
const degreesToRadians = vec.degreesToRadians;

pub const Options = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    pr: ?std.Progress.Node = null,
    sampler: Sampler,
    concurrency: usize = 0,
    image_width: usize,
    aspect_ratio: f32 = 16.0 / 9.0,
    path: []const u8,
};

pub fn render(world: World, options: Options) !void {
    const io = options.io;
    const gpa = options.gpa;

    const image_height: u32 =
        @max(
            1,
            @as(u32, @trunc(@as(vec.Float, @floatFromInt(options.image_width)) /
                options.aspect_ratio)),
        );
    const pr: std.Progress.Node = options.pr orelse std.Progress.start(io, .{
        .root_name = "raytracing",
        .estimated_total_items = image_height,
    });
    defer pr.end();

    const concurrency = if (options.concurrency == 0)
        try std.Thread.getCpuCount()
    else
        options.concurrency;

    var buffer = try gpa.alloc(u8, 4 * 1024 * 1024);
    _ = &buffer;

    var writer: std.Io.Writer = .fixed(buffer);
    _ = &writer;

    var group: std.Io.Group = .init;
    var semaphore: std.Io.Semaphore = .{ .permits = concurrency };
    var colors: []Color = try gpa.alloc(
        Color,
        options.image_width * image_height,
    );
    _ = &colors;

    const Context = struct {
        io: std.Io,
        semaphore: *std.Io.Semaphore,
        sampler: Sampler,
        image_width: usize,
        image_height: usize,
        progress: std.Progress.Node,
        world: World,

        pub fn worker(ctx: *@This(), result: []Color, row: u32) !void {
            try ctx.semaphore.wait(ctx.io);
            defer ctx.progress.completeOne();
            defer ctx.semaphore.post(ctx.io);

            var prng: std.Random.DefaultPrng = .init(row);
            const rand = prng.random();

            for (0..ctx.image_width) |col| {
                result[col] = ctx.sampler.sample(ctx.world, rand, @intCast(col), row);
            }
        }
    };

    var ctx: Context = .{
        .io = io,
        .progress = pr,
        .semaphore = &semaphore,
        .world = world,
        .sampler = options.sampler,
        .image_width = options.image_width,
        .image_height = image_height,
    };

    for (0..image_height) |j| {
        try group.concurrent(
            io,
            Context.worker,
            .{
                &ctx,
                colors[options.image_width * j ..][0..options.image_width],
                @as(u32, @intCast(j)),
            },
        );
    }

    try group.await(options.io);

    var written: usize = blk: {
        var header_buffer: [64]u8 = undefined;

        break :blk try writer.write(try std.mem.print(
            &header_buffer,
            "P3\n{d} {d}\n255\n",
            .{ options.image_width, image_height },
        ));
    };

    for (colors) |value| {
        written += try vec.write(value, &writer);
    }

    try writer.flush();

    const image: zigimg.Image = try .fromMemory(gpa, buffer[0..written]);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try image.writeToFilePath(
        gpa,
        io,
        options.path,
        &write_buffer,
        .{
            .png = .{},
        },
    );
}
