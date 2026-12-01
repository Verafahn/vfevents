const std = @import("std");
const vfevents = @import("vfevents");

const win32 = @import("win32.zig");

const Key = vfevents.Key;
const Modifiers = vfevents.Modifiers;

/// Keyboard-related conversions.
pub const key = struct {
    /// Converts a Windows virtual-key code to an interface key.
    pub fn fromVirtualKey(value: u16) Key {
        return switch (value) {
            win32.vk_back => .backspace,
            win32.vk_tab => .tab,
            win32.vk_return => .enter,
            win32.vk_shift, win32.vk_lshift => .left_shift,
            win32.vk_rshift => .right_shift,
            win32.vk_control, win32.vk_lcontrol => .left_control,
            win32.vk_rcontrol => .right_control,
            win32.vk_menu, win32.vk_lmenu => .left_alt,
            win32.vk_rmenu => .right_alt,
            win32.vk_pause => .pause,
            win32.vk_capital => .caps_lock,
            win32.vk_escape => .escape,
            win32.vk_space => .space,
            win32.vk_prior => .page_up,
            win32.vk_next => .page_down,
            win32.vk_end => .end,
            win32.vk_home => .home,
            win32.vk_left => .left,
            win32.vk_up => .up,
            win32.vk_right => .right,
            win32.vk_down => .down,
            win32.vk_snapshot => .print_screen,
            win32.vk_insert => .insert,
            win32.vk_delete => .delete,
            win32.vk_lwin => .left_super,
            win32.vk_rwin => .right_super,
            win32.vk_apps => .menu,
            win32.vk_multiply => .kp_multiply,
            win32.vk_add => .kp_add,
            win32.vk_subtract => .kp_subtract,
            win32.vk_decimal => .kp_decimal,
            win32.vk_divide => .kp_divide,
            win32.vk_numlock => .num_lock,
            win32.vk_scroll => .scroll_lock,
            win32.vk_oem_1 => .semicolon,
            win32.vk_oem_plus => .equal,
            win32.vk_oem_comma => .comma,
            win32.vk_oem_minus => .minus,
            win32.vk_oem_period => .period,
            win32.vk_oem_2 => .slash,
            win32.vk_oem_3 => .grave_accent,
            win32.vk_oem_4 => .left_bracket,
            win32.vk_oem_5, win32.vk_oem_102 => .backslash,
            win32.vk_oem_6 => .right_bracket,
            win32.vk_oem_7 => .apostrophe,
            else => blk: {
                if (value >= win32.vk_numpad0 and value <= win32.vk_numpad9) {
                    break :blk @fromBackingInt(@intCast(320 + (value - win32.vk_numpad0)));
                }
                if (value >= win32.vk_f1 and value <= win32.vk_f24) {
                    break :blk @fromBackingInt(@intCast(290 + (value - win32.vk_f1)));
                }
                break :blk std.enums.fromInt(Key, value) orelse .unknown;
            },
        };
    }
};

/// Modifier-related conversions.
pub const modifiers = struct {
    /// Returns the modifier keys currently held.
    pub fn current() Modifiers {
        return .{
            .shift = isDown(win32.vk_shift) or isDown(win32.vk_lshift) or isDown(win32.vk_rshift),
            .control = isDown(win32.vk_control) or isDown(win32.vk_lcontrol) or isDown(win32.vk_rcontrol),
            .alt = isDown(win32.vk_menu) or isDown(win32.vk_lmenu) or isDown(win32.vk_rmenu),
            .super = isDown(win32.vk_lwin) or isDown(win32.vk_rwin),
            .caps_lock = isToggled(win32.vk_capital),
            .num_lock = isToggled(win32.vk_numlock),
        };
    }

    fn isDown(virtual_key: c_int) bool {
        const state: u16 = @bitCast(win32.getKeyState(virtual_key));
        return (state & 0x8000) != 0;
    }

    fn isToggled(virtual_key: c_int) bool {
        const state: u16 = @bitCast(win32.getKeyState(virtual_key));
        return (state & 0x0001) != 0;
    }
};
