const backend = @import("Backend.zig");
const glfw_binding = @import("glfw");

/// A GLFW event backend.
pub const Backend = backend.Backend;
/// The options of `Backend.init`.
pub const Options = backend.Backend.Options;
/// The GLFW binding used by the backend, re-exported for window management.
pub const glfw = glfw_binding;
