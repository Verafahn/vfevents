const backend = @import("Backend.zig");
const win32_binding = @import("win32.zig");
const builtin = @import("builtin");

/// A Windows API event backend.
pub const Backend = backend.Backend;
/// The options of `Backend.init`.
pub const Options = backend.Backend.Options;
/// The Windows API declarations used by the backend.
pub const win32 = win32_binding;

comptime {
    if (builtin.os.tag != .windows) {
        @compileError("The windows backend is only available on Windows.");
    }
}
