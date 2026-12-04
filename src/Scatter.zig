const vec = @import("vec.zig");
const Ray = @import("Ray.zig");
const ProbDistribFn = @import("pdf.zig").ProbDistribFn;

attenuation: vec.Color,

behaviour: union(enum) {
    diffuse: struct {
        pdf: ProbDistribFn,
    },
    specular: struct {
        ray: Ray,
    },
}
