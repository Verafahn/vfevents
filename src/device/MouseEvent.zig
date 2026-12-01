const button_state = @import("ButtonState.zig");
const modifiers_type = @import("Modifiers.zig");

/// A mouse button.
pub const Button = enum(u8) {
    left,
    right,
    middle,
    button_4,
    button_5,
    button_6,
    button_7,
    button_8,
};

/// A mouse event.
pub const MouseEvent = union(enum) {
    /// The cursor moved.
    moved: struct {
        x: f64,
        y: f64,
    },
    /// A button was pressed or released.
    button: struct {
        button: Button,
        state: button_state.ButtonState,
        modifiers: modifiers_type.Modifiers,
    },
    /// The scroll wheel or a touchpad gesture scrolled.
    scrolled: struct {
        x_offset: f64,
        y_offset: f64,
    },
    /// The cursor entered the window.
    entered,
    /// The cursor left the window.
    left,
};
