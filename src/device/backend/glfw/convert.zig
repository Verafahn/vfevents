const std = @import("std");
const glfw = @import("glfw");
const vfevents = @import("vfevents");

const ButtonState = vfevents.ButtonState;
const GamepadAxis = vfevents.GamepadAxis;
const GamepadButton = vfevents.GamepadButton;
const Key = vfevents.Key;
const Modifiers = vfevents.Modifiers;
const MouseButton = vfevents.MouseButton;

/// Window-related conversions.
pub const window = struct {
    /// Converts a GLFW size to an unsigned size, mapping negative values to zero.
    pub inline fn size(value: c_int) u32 {
        return if (value > 0) @intCast(value) else 0;
    }
};

/// Keyboard-related conversions.
pub const key = struct {
    /// Converts a GLFW key token to an interface key.
    pub inline fn fromGlfw(value: c_int) Key {
        if (value < 0) return .unknown;
        return std.enums.fromInt(Key, value) orelse .unknown;
    }

    /// Converts a GLFW key action to an interface button state.
    pub inline fn stateFromGlfw(value: c_int) ButtonState {
        return switch (value) {
            glfw.GLFW_RELEASE => .release,
            glfw.GLFW_REPEAT => .repeat,
            else => .press,
        };
    }
};

/// Modifier-related conversions.
pub const modifiers = struct {
    /// Converts GLFW modifier flags to interface modifiers.
    pub inline fn fromGlfw(value: c_int) Modifiers {
        return .{
            .shift = (value & glfw.GLFW_MOD_SHIFT) != 0,
            .control = (value & glfw.GLFW_MOD_CONTROL) != 0,
            .alt = (value & glfw.GLFW_MOD_ALT) != 0,
            .super = (value & glfw.GLFW_MOD_SUPER) != 0,
            .caps_lock = (value & glfw.GLFW_MOD_CAPS_LOCK) != 0,
            .num_lock = (value & glfw.GLFW_MOD_NUM_LOCK) != 0,
        };
    }
};

/// Mouse button conversions.
pub const mouse_button = struct {
    /// Converts a GLFW mouse button token to an interface button.
    pub inline fn fromGlfw(value: c_int) ?MouseButton {
        if (value < 0) return null;
        return std.enums.fromInt(MouseButton, value);
    }
};

/// Gamepad button conversions.
pub const gamepad_button = struct {
    /// Converts a GLFW gamepad button token to an interface button.
    pub inline fn fromGlfw(value: usize) ?GamepadButton {
        return std.enums.fromInt(GamepadButton, value);
    }
};

/// Gamepad axis conversions.
pub const gamepad_axis = struct {
    /// Converts a GLFW gamepad axis token to an interface axis.
    pub inline fn fromGlfw(value: usize) ?GamepadAxis {
        return std.enums.fromInt(GamepadAxis, value);
    }
};
