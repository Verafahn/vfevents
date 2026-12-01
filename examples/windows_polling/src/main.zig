const std = @import("std");
const vfevents = @import("vfevents");
const windows_backend = @import("vfevents_windows");

const win32 = windows_backend.win32;

const HINSTANCE = std.os.windows.HINSTANCE;
const HWND = std.os.windows.HWND;

const WNDCLASSW = extern struct {
    style: u32 = 0,
    lpfnWndProc: ?win32.WNDPROC = null,
    cbClsExtra: c_int = 0,
    cbWndExtra: c_int = 0,
    hInstance: ?HINSTANCE = null,
    hIcon: ?*anyopaque = null,
    hCursor: ?*anyopaque = null,
    hbrBackground: ?*anyopaque = null,
    lpszMenuName: ?[*:0]const u16 = null,
    lpszClassName: ?[*:0]const u16 = null,
};

const registerClass = @extern(
    *const fn (*const WNDCLASSW) callconv(.winapi) u16,
    .{ .name = "RegisterClassW", .library_name = "user32" },
);
const createWindowEx = @extern(
    *const fn (
        u32,
        [*:0]const u16,
        [*:0]const u16,
        u32,
        c_int,
        c_int,
        c_int,
        c_int,
        ?HWND,
        ?*anyopaque,
        ?HINSTANCE,
        ?*anyopaque,
    ) callconv(.winapi) ?HWND,
    .{ .name = "CreateWindowExW", .library_name = "user32" },
);
const showWindow = @extern(
    *const fn (HWND, c_int) callconv(.winapi) c_int,
    .{ .name = "ShowWindow", .library_name = "user32" },
);
const updateWindow = @extern(
    *const fn (HWND) callconv(.winapi) c_int,
    .{ .name = "UpdateWindow", .library_name = "user32" },
);
const destroyWindow = @extern(
    *const fn (HWND) callconv(.winapi) c_int,
    .{ .name = "DestroyWindow", .library_name = "user32" },
);
const getModuleHandle = @extern(
    *const fn (?[*:0]const u16) callconv(.winapi) ?HINSTANCE,
    .{ .name = "GetModuleHandleW", .library_name = "kernel32" },
);
const sleep = @extern(
    *const fn (u32) callconv(.winapi) void,
    .{ .name = "Sleep", .library_name = "kernel32" },
);

const cs_hredraw = 0x0002;
const cs_vredraw = 0x0001;
const ws_overlappedwindow = 0x00cf0000;
const sw_show = 5;
const cw_usedefault: c_int = -2147483648;

pub fn main() !void {
    const instance = getModuleHandle(null) orelse return error.ModuleHandleFailed;
    const class_name = std.unicode.utf8ToUtf16LeStringLiteral("vfevents.windows.example");

    var window_class: WNDCLASSW = .{
        .style = cs_hredraw | cs_vredraw,
        .lpfnWndProc = win32.defWindowProc,
        .hInstance = instance,
        .lpszClassName = class_name,
    };
    if (registerClass(&window_class) == 0) return error.RegisterClassFailed;

    const title = std.unicode.utf8ToUtf16LeStringLiteral("vfevents: Windows polling");
    const hwnd = createWindowEx(
        0,
        class_name,
        title,
        ws_overlappedwindow,
        cw_usedefault,
        cw_usedefault,
        960,
        540,
        null,
        null,
        instance,
        null,
    ) orelse return error.WindowCreationFailed;

    _ = showWindow(hwnd, sw_show);
    _ = updateWindow(hwnd);

    var backend: windows_backend.Backend = undefined;
    backend.init(.{ .hwnd = hwnd });

    const window_events = backend.window();
    const keyboard_events = backend.keyboard();
    const mouse_events = backend.mouse();

    var frame: usize = 0;
    var close = false;
    while (frame < 180 and !close) : (frame += 1) {
        while (window_events.pollEvent()) |event| {
            std.debug.print("window: {s}\n", .{@tagName(event)});
            if (event == .close_requested) close = true;
        }

        while (keyboard_events.pollEvent()) |event| {
            switch (event) {
                .key => |value| std.debug.print(
                    "keyboard: {s} {s}\n",
                    .{ @tagName(value.key), @tagName(value.state) },
                ),
                .text => |value| std.debug.print("text: U+{X}\n", .{value.codepoint}),
            }
        }

        while (mouse_events.pollEvent()) |event| {
            std.debug.print("mouse: {s}\n", .{@tagName(event)});
        }

        sleep(16);
    }

    backend.deinit();
    _ = destroyWindow(hwnd);

    std.debug.print("finished after {d} frames\n", .{frame});
}
