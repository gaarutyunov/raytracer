const vec = @import("vec.zig");
const Ray = @import("Ray.zig");
const Func = @import("pdf.zig").Func;

attenuation: vec.Color,

behaviour: union(enum) {
    diffuse: struct {
        pdf: Func,
    },
    specular: struct {
        ray: Ray,
    },
}
