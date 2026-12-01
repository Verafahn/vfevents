const std = @import("std");

pub const HWND = std.os.windows.HWND;
pub const HINSTANCE = std.os.windows.HINSTANCE;
pub const UINT = c_uint;
pub const WPARAM = usize;
pub const LPARAM = isize;
pub const LRESULT = isize;
pub const BOOL = c_int;
pub const DWORD = u32;
pub const ATOM = u16;
pub const WCHAR = u16;

pub const WNDPROC = *const fn (HWND, UINT, WPARAM, LPARAM) callconv(.winapi) LRESULT;

pub const POINT = extern struct {
    x: i32 = 0,
    y: i32 = 0,
};

pub const RECT = extern struct {
    left: i32 = 0,
    top: i32 = 0,
    right: i32 = 0,
    bottom: i32 = 0,
};

pub const MSG = extern struct {
    hwnd: ?HWND = null,
    message: UINT = 0,
    wparam: WPARAM = 0,
    lparam: LPARAM = 0,
    time: DWORD = 0,
    point: POINT = .{},
    private: DWORD = 0,
};

pub const TRACKMOUSEEVENT = extern struct {
    cbSize: DWORD = @sizeOf(TRACKMOUSEEVENT),
    dwFlags: DWORD = 0,
    hwndTrack: ?HWND = null,
    dwHoverTime: DWORD = 0,
};

pub const wheel_delta = 120;

pub const gwlp_wndproc = -4;

pub const pm_remove = 0x0001;

pub const tme_leave = 0x00000002;

pub const wm_close = 0x0010;
pub const wm_move = 0x0003;
pub const wm_size = 0x0005;
pub const wm_setfocus = 0x0007;
pub const wm_killfocus = 0x0008;
pub const wm_paint = 0x000f;
pub const wm_keydown = 0x0100;
pub const wm_keyup = 0x0101;
pub const wm_char = 0x0102;
pub const wm_syskeydown = 0x0104;
pub const wm_syskeyup = 0x0105;
pub const wm_mousemove = 0x0200;
pub const wm_lbuttondown = 0x0201;
pub const wm_lbuttonup = 0x0202;
pub const wm_rbuttondown = 0x0204;
pub const wm_rbuttonup = 0x0205;
pub const wm_mbuttondown = 0x0207;
pub const wm_mbuttonup = 0x0208;
pub const wm_mousewheel = 0x020a;
pub const wm_xbuttondown = 0x020b;
pub const wm_xbuttonup = 0x020c;
pub const wm_mousehwheel = 0x020e;
pub const wm_mouseleave = 0x02a3;
pub const wm_dpichanged = 0x02e0;

pub const size_restored = 0;
pub const size_minimized = 1;
pub const size_maximized = 2;

pub const xbutton1 = 0x0001;
pub const xbutton2 = 0x0002;

pub const vk_back = 0x08;
pub const vk_tab = 0x09;
pub const vk_return = 0x0d;
pub const vk_shift = 0x10;
pub const vk_control = 0x11;
pub const vk_menu = 0x12;
pub const vk_pause = 0x13;
pub const vk_capital = 0x14;
pub const vk_escape = 0x1b;
pub const vk_space = 0x20;
pub const vk_prior = 0x21;
pub const vk_next = 0x22;
pub const vk_end = 0x23;
pub const vk_home = 0x24;
pub const vk_left = 0x25;
pub const vk_up = 0x26;
pub const vk_right = 0x27;
pub const vk_down = 0x28;
pub const vk_snapshot = 0x2c;
pub const vk_insert = 0x2d;
pub const vk_delete = 0x2e;
pub const vk_lwin = 0x5b;
pub const vk_rwin = 0x5c;
pub const vk_apps = 0x5d;
pub const vk_numpad0 = 0x60;
pub const vk_numpad9 = 0x69;
pub const vk_multiply = 0x6a;
pub const vk_add = 0x6b;
pub const vk_subtract = 0x6d;
pub const vk_decimal = 0x6e;
pub const vk_divide = 0x6f;
pub const vk_f1 = 0x70;
pub const vk_f24 = 0x87;
pub const vk_numlock = 0x90;
pub const vk_scroll = 0x91;
pub const vk_lshift = 0xa0;
pub const vk_rshift = 0xa1;
pub const vk_lcontrol = 0xa2;
pub const vk_rcontrol = 0xa3;
pub const vk_lmenu = 0xa4;
pub const vk_rmenu = 0xa5;
pub const vk_oem_1 = 0xba;
pub const vk_oem_plus = 0xbb;
pub const vk_oem_comma = 0xbc;
pub const vk_oem_minus = 0xbd;
pub const vk_oem_period = 0xbe;
pub const vk_oem_2 = 0xbf;
pub const vk_oem_3 = 0xc0;
pub const vk_oem_4 = 0xdb;
pub const vk_oem_5 = 0xdc;
pub const vk_oem_6 = 0xdd;
pub const vk_oem_7 = 0xde;
pub const vk_oem_102 = 0xe2;

const SetWindowLongPtrW = @extern(
    *const fn (HWND, c_int, isize) callconv(.winapi) isize,
    .{ .name = "SetWindowLongPtrW", .library_name = "user32" },
);
const SetWindowLongW = @extern(
    *const fn (HWND, c_int, i32) callconv(.winapi) i32,
    .{ .name = "SetWindowLongW", .library_name = "user32" },
);
const CallWindowProcW = @extern(
    *const fn (WNDPROC, HWND, UINT, WPARAM, LPARAM) callconv(.winapi) LRESULT,
    .{ .name = "CallWindowProcW", .library_name = "user32" },
);
const DefWindowProcW = @extern(
    *const fn (HWND, UINT, WPARAM, LPARAM) callconv(.winapi) LRESULT,
    .{ .name = "DefWindowProcW", .library_name = "user32" },
);
const PeekMessageW = @extern(
    *const fn (*MSG, ?HWND, UINT, UINT, UINT) callconv(.winapi) BOOL,
    .{ .name = "PeekMessageW", .library_name = "user32" },
);
const TranslateMessage = @extern(
    *const fn (*const MSG) callconv(.winapi) BOOL,
    .{ .name = "TranslateMessage", .library_name = "user32" },
);
const DispatchMessageW = @extern(
    *const fn (*const MSG) callconv(.winapi) LRESULT,
    .{ .name = "DispatchMessageW", .library_name = "user32" },
);
const TrackMouseEvent = @extern(
    *const fn (*TRACKMOUSEEVENT) callconv(.winapi) BOOL,
    .{ .name = "TrackMouseEvent", .library_name = "user32" },
);
const GetKeyState = @extern(
    *const fn (c_int) callconv(.winapi) i16,
    .{ .name = "GetKeyState", .library_name = "user32" },
);
const SetPropW = @extern(
    *const fn (HWND, [*:0]const u16, ?*anyopaque) callconv(.winapi) BOOL,
    .{ .name = "SetPropW", .library_name = "user32" },
);
const GetPropW = @extern(
    *const fn (HWND, [*:0]const u16) callconv(.winapi) ?*anyopaque,
    .{ .name = "GetPropW", .library_name = "user32" },
);
const RemovePropW = @extern(
    *const fn (HWND, [*:0]const u16) callconv(.winapi) ?*anyopaque,
    .{ .name = "RemovePropW", .library_name = "user32" },
);

/// Replaces the window procedure, supporting both 32-bit and 64-bit Windows.
pub fn setWindowProc(hwnd: HWND, procedure: WNDPROC) isize {
    if (@sizeOf(usize) == 8) {
        return SetWindowLongPtrW(hwnd, gwlp_wndproc, @intCast(@intFromPtr(procedure)));
    }
    return @intCast(SetWindowLongW(hwnd, gwlp_wndproc, @intCast(@intFromPtr(procedure))));
}

pub const callWindowProc = CallWindowProcW;
pub const defWindowProc = DefWindowProcW;
pub const peekMessage = PeekMessageW;
pub const translateMessage = TranslateMessage;
pub const dispatchMessage = DispatchMessageW;
pub const trackMouseEvent = TrackMouseEvent;
pub const getKeyState = GetKeyState;
pub const setProp = SetPropW;
pub const getProp = GetPropW;
pub const removeProp = RemovePropW;

/// The name of the window property that stores the backend pointer.
pub const backend_property = std.unicode.utf8ToUtf16LeStringLiteral("vfevents.backend");

/// Helpers for the 16-bit halves of message parameters.
pub const word = struct {
    /// Returns the low 16 bits of a message parameter.
    pub inline fn low(value: usize) u16 {
        return @truncate(value);
    }

    /// Returns the high 16 bits of a message parameter.
    pub inline fn high(value: usize) u16 {
        return @truncate(value >> 16);
    }

    /// Returns the low 16 bits of a message parameter, interpreted as signed.
    pub inline fn signedLow(value: usize) i16 {
        return @bitCast(low(value));
    }

    /// Returns the high 16 bits of a message parameter, interpreted as signed.
    pub inline fn signedHigh(value: usize) i16 {
        return @bitCast(high(value));
    }
};
