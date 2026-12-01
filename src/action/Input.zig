const std = @import("std");

const event_type = @import("../device/Event.zig");
const gamepad_event = @import("../device/GamepadEvent.zig");
const keyboard_event = @import("../device/KeyboardEvent.zig");
const key_type = @import("../device/Key.zig");
const modifiers_type = @import("../device/Modifiers.zig");
const mouse_event = @import("../device/MouseEvent.zig");
const window_event = @import("../device/WindowEvent.zig");

const Event = event_type.Event;
const GamepadEvent = gamepad_event.GamepadEvent;
const KeyboardEvent = keyboard_event.KeyboardEvent;
const Key = key_type.Key;
const Modifiers = modifiers_type.Modifiers;
const MouseEvent = mouse_event.MouseEvent;
const WindowEvent = window_event.WindowEvent;

const gamepad_axis_count = @typeInfo(gamepad_event.Axis).@"enum".field_names.len;

/// The accumulated input state of one frame.
///
/// Events update their corresponding state; transient members such as
/// `pressed` and `resized` are cleared by `beginFrame`.
pub const Input = struct {
    window: WindowState = .{},
    keyboard: KeyboardState = .{},
    mouse: MouseState = .{},
    gamepad: GamepadInput = .{},

    /// Clears all transient state.
    pub fn beginFrame(self: *Input) void {
        self.window.beginFrame();
        self.keyboard.beginFrame();
        self.mouse.beginFrame();
        self.gamepad.beginFrame();
    }

    /// Applies an input event to the state.
    pub fn apply(self: *Input, event: Event) void {
        switch (event) {
            .window => |value| self.applyWindow(value),
            .keyboard => |value| self.applyKeyboard(value),
            .mouse => |value| self.applyMouse(value),
            .gamepad => |value| self.applyGamepad(value),
        }
    }

    fn applyWindow(self: *Input, event: WindowEvent) void {
        switch (event) {
            .close_requested => self.window.close_requested = true,
            .focus_gained => {
                self.window.focused = true;
                self.window.gained_focus = true;
            },
            .focus_lost => {
                self.window.focused = false;
                self.window.lost_focus = true;
            },
            .iconified => self.window.iconified = true,
            .restored => {
                self.window.iconified = false;
                self.window.maximized = false;
            },
            .maximized => self.window.maximized = true,
            .moved => |value| {
                self.window.x = value.x;
                self.window.y = value.y;
                self.window.moved = true;
            },
            .resized => |value| {
                self.window.width = value.width;
                self.window.height = value.height;
                self.window.resized = true;
            },
            .framebuffer_resized => |value| {
                self.window.framebuffer_width = value.width;
                self.window.framebuffer_height = value.height;
                self.window.framebuffer_resized = true;
            },
            .content_scale_changed => |value| {
                self.window.x_scale = value.x_scale;
                self.window.y_scale = value.y_scale;
                self.window.content_scale_changed = true;
            },
            .refreshed => self.window.refreshed = true,
        }
    }

    fn applyKeyboard(self: *Input, event: KeyboardEvent) void {
        switch (event) {
            .key => |value| {
                self.keyboard.modifiers = value.modifiers;
                switch (value.state) {
                    .press => {
                        self.keyboard.down.insert(value.key);
                        self.keyboard.pressed.insert(value.key);
                    },
                    .release => {
                        self.keyboard.down.remove(value.key);
                        self.keyboard.released.insert(value.key);
                    },
                    .repeat => {
                        self.keyboard.down.insert(value.key);
                        self.keyboard.repeated.insert(value.key);
                    },
                }
            },
            .text => {},
        }
    }

    fn applyMouse(self: *Input, event: MouseEvent) void {
        switch (event) {
            .moved => |value| {
                self.mouse.x = value.x;
                self.mouse.y = value.y;
            },
            .button => |value| {
                self.mouse.modifiers = value.modifiers;
                switch (value.state) {
                    .press => {
                        self.mouse.down.insert(value.button);
                        self.mouse.pressed.insert(value.button);
                    },
                    .release => {
                        self.mouse.down.remove(value.button);
                        self.mouse.released.insert(value.button);
                    },
                    .repeat => self.mouse.down.insert(value.button),
                }
            },
            .scrolled => |value| {
                self.mouse.scroll_x += value.x_offset;
                self.mouse.scroll_y += value.y_offset;
            },
            .entered => {
                self.mouse.inside = true;
                self.mouse.entered = true;
            },
            .left => {
                self.mouse.inside = false;
                self.mouse.left = true;
            },
        }
    }

    fn applyGamepad(self: *Input, event: GamepadEvent) void {
        switch (event) {
            .connected => |id| {
                if (id >= gamepad_event.max_devices) return;
                self.gamepad.devices[id] = .{ .connected = true };
            },
            .disconnected => |id| {
                if (id >= gamepad_event.max_devices) return;
                self.gamepad.devices[id] = .{};
            },
            .button => |value| {
                if (value.id >= gamepad_event.max_devices) return;
                const device = &self.gamepad.devices[value.id];
                switch (value.state) {
                    .press => {
                        device.down.insert(value.button);
                        device.pressed.insert(value.button);
                    },
                    .release => {
                        device.down.remove(value.button);
                        device.released.insert(value.button);
                    },
                    .repeat => device.down.insert(value.button),
                }
            },
            .axis => |value| {
                if (value.id >= gamepad_event.max_devices) return;
                self.gamepad.devices[value.id].axes[@backingInt(value.axis)] = value.value;
            },
        }
    }
};

/// The last known window state.
pub const WindowState = struct {
    focused: bool = false,
    iconified: bool = false,
    maximized: bool = false,
    width: u32 = 0,
    height: u32 = 0,
    framebuffer_width: u32 = 0,
    framebuffer_height: u32 = 0,
    x: i32 = 0,
    y: i32 = 0,
    x_scale: f32 = 1.0,
    y_scale: f32 = 1.0,
    /// Latches after the first close request until the application clears it.
    close_requested: bool = false,
    /// Set when a resize event was applied in the current frame.
    resized: bool = false,
    /// Set when a framebuffer resize event was applied in the current frame.
    framebuffer_resized: bool = false,
    /// Set when a move event was applied in the current frame.
    moved: bool = false,
    /// Set when a content scale event was applied in the current frame.
    content_scale_changed: bool = false,
    /// Set when a refresh event was applied in the current frame.
    refreshed: bool = false,
    /// Set when focus was gained in the current frame.
    gained_focus: bool = false,
    /// Set when focus was lost in the current frame.
    lost_focus: bool = false,

    /// Clears all transient state.
    pub fn beginFrame(self: *WindowState) void {
        self.gained_focus = false;
        self.lost_focus = false;
        self.resized = false;
        self.framebuffer_resized = false;
        self.moved = false;
        self.content_scale_changed = false;
        self.refreshed = false;
    }
};

/// The last known keyboard state.
pub const KeyboardState = struct {
    down: std.EnumSet(Key) = .empty,
    pressed: std.EnumSet(Key) = .empty,
    released: std.EnumSet(Key) = .empty,
    repeated: std.EnumSet(Key) = .empty,
    modifiers: Modifiers = .{},

    /// Clears all transient state.
    pub inline fn beginFrame(self: *KeyboardState) void {
        self.pressed = .empty;
        self.released = .empty;
        self.repeated = .empty;
    }

    /// Returns whether the key is currently held.
    pub inline fn isDown(self: KeyboardState, key: Key) bool {
        return self.down.contains(key);
    }

    /// Returns whether the key was pressed in the current frame.
    pub inline fn wasPressed(self: KeyboardState, key: Key) bool {
        return self.pressed.contains(key);
    }

    /// Returns whether the key was released in the current frame.
    pub inline fn wasReleased(self: KeyboardState, key: Key) bool {
        return self.released.contains(key);
    }

    /// Returns whether the key auto-repeated in the current frame.
    pub inline fn wasRepeated(self: KeyboardState, key: Key) bool {
        return self.repeated.contains(key);
    }
};

/// The last known mouse state.
pub const MouseState = struct {
    down: std.EnumSet(mouse_event.Button) = .empty,
    pressed: std.EnumSet(mouse_event.Button) = .empty,
    released: std.EnumSet(mouse_event.Button) = .empty,
    modifiers: Modifiers = .{},
    /// The cursor position in screen coordinates.
    x: f64 = 0,
    y: f64 = 0,
    /// The accumulated scroll offset of the current frame.
    scroll_x: f64 = 0,
    scroll_y: f64 = 0,
    /// Whether the cursor is inside the window.
    inside: bool = false,
    /// Set when the cursor entered the window in the current frame.
    entered: bool = false,
    /// Set when the cursor left the window in the current frame.
    left: bool = false,

    /// Clears all transient state.
    pub fn beginFrame(self: *MouseState) void {
        self.pressed = .empty;
        self.released = .empty;
        self.scroll_x = 0;
        self.scroll_y = 0;
        self.entered = false;
        self.left = false;
    }

    /// Returns whether the button is currently held.
    pub inline fn isDown(self: MouseState, button: mouse_event.Button) bool {
        return self.down.contains(button);
    }

    /// Returns whether the button was pressed in the current frame.
    pub inline fn wasPressed(self: MouseState, button: mouse_event.Button) bool {
        return self.pressed.contains(button);
    }

    /// Returns whether the button was released in the current frame.
    pub inline fn wasReleased(self: MouseState, button: mouse_event.Button) bool {
        return self.released.contains(button);
    }
};

/// The last known state of one gamepad.
pub const GamepadState = struct {
    connected: bool = false,
    down: std.EnumSet(gamepad_event.Button) = .empty,
    pressed: std.EnumSet(gamepad_event.Button) = .empty,
    released: std.EnumSet(gamepad_event.Button) = .empty,
    axes: [gamepad_axis_count]f32 = @splat(0),

    /// Clears all transient state.
    pub inline fn beginFrame(self: *GamepadState) void {
        self.pressed = .empty;
        self.released = .empty;
    }

    /// Returns whether the button is currently held.
    pub inline fn isDown(self: GamepadState, button: gamepad_event.Button) bool {
        return self.down.contains(button);
    }

    /// Returns whether the button was pressed in the current frame.
    pub inline fn wasPressed(self: GamepadState, button: gamepad_event.Button) bool {
        return self.pressed.contains(button);
    }

    /// Returns whether the button was released in the current frame.
    pub inline fn wasReleased(self: GamepadState, button: gamepad_event.Button) bool {
        return self.released.contains(button);
    }

    /// Returns the current value of an axis.
    pub inline fn axis(self: GamepadState, value: gamepad_event.Axis) f32 {
        return self.axes[@backingInt(value)];
    }
};

/// The last known state of all gamepads.
pub const GamepadInput = struct {
    devices: [gamepad_event.max_devices]GamepadState = @splat(.{}),

    /// Clears all transient state.
    pub fn beginFrame(self: *GamepadInput) void {
        for (&self.devices) |*gamepad| gamepad.beginFrame();
    }

    /// Returns the state of the gamepad with the given index.
    ///
    /// # Panic
    /// `id` is not below `max_gamepads`.
    pub inline fn device(self: *const GamepadInput, id: u8) *const GamepadState {
        std.debug.assert(id < gamepad_event.max_devices);
        return &self.devices[id];
    }
};
