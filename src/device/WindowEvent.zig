/// A window event.
pub const WindowEvent = union(enum) {
    /// The user or the window manager requested that the window close.
    close_requested,
    /// The window gained keyboard focus.
    focus_gained,
    /// The window lost keyboard focus.
    focus_lost,
    /// The window was minimized.
    iconified,
    /// The window returned to its normal state.
    restored,
    /// The window was maximized.
    maximized,
    /// The content area moved.
    moved: struct {
        x: i32,
        y: i32,
    },
    /// The content area changed size, in screen coordinates.
    resized: struct {
        width: u32,
        height: u32,
    },
    /// The framebuffer changed size, in pixels.
    framebuffer_resized: struct {
        width: u32,
        height: u32,
    },
    /// The content scale changed.
    content_scale_changed: struct {
        x_scale: f32,
        y_scale: f32,
    },
    /// The window content should be redrawn.
    refreshed,
};
