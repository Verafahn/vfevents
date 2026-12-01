const button_state = @import("ButtonState.zig");
const key_type = @import("Key.zig");
const modifiers_type = @import("Modifiers.zig");

/// A keyboard event.
pub const KeyboardEvent = union(enum) {
    /// A key was pressed, released, or repeated.
    key: struct {
        key: key_type.Key,
        state: button_state.ButtonState,
        modifiers: modifiers_type.Modifiers,
    },
    /// A Unicode code point was produced as text input.
    ///
    /// Control code points (below 32, or between 127 and 159) are not reported.
    text: struct {
        codepoint: u21,
    },
};
