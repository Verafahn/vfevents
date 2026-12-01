const std = @import("std");
const vfevents = @import("vfevents");

const Action = enum {
    move_left,
    move_right,
    jump,
    quit,
};

const Map = vfevents.ActionMap(Action);
const Processor = vfevents.Processor;

fn whenMoveLeft(context: ?*anyopaque, processor: *Processor) bool {
    _ = context;
    const input = processor.input();
    if (input.keyboard.isDown(.a) or input.keyboard.isDown(.left)) return true;

    const gamepad = input.gamepad.device(0);
    return gamepad.connected and
        (gamepad.isDown(.dpad_left) or gamepad.axis(.left_x) < -0.5);
}

fn whenMoveRight(context: ?*anyopaque, processor: *Processor) bool {
    _ = context;
    const input = processor.input();
    if (input.keyboard.isDown(.d) or input.keyboard.isDown(.right)) return true;

    const gamepad = input.gamepad.device(0);
    return gamepad.connected and
        (gamepad.isDown(.dpad_right) or gamepad.axis(.left_x) > 0.5);
}

fn whenJump(context: ?*anyopaque, processor: *Processor) bool {
    _ = context;
    const input = processor.input();
    return input.keyboard.wasPressed(.space) or input.gamepad.device(0).wasPressed(.a);
}

fn whenQuit(context: ?*anyopaque, processor: *Processor) bool {
    _ = context;
    return processor.input().keyboard.wasPressed(.escape);
}

fn thenJump(context: ?*anyopaque, processor: *Processor) void {
    _ = context;
    _ = processor;
    std.debug.print("  [action] jump\n", .{});
}

fn thenMoveLeft(context: ?*anyopaque, processor: *Processor) void {
    _ = context;
    _ = processor;
    std.debug.print("  [action] move_left\n", .{});
}

fn thenMoveRight(context: ?*anyopaque, processor: *Processor) void {
    _ = context;
    _ = processor;
    std.debug.print("  [action] move_right\n", .{});
}

fn thenQuit(context: ?*anyopaque, processor: *Processor) void {
    _ = context;
    _ = processor;
    std.debug.print("  [action] quit\n", .{});
}

/// An in-memory implementation of one event interface.
fn Mock(comptime Interface: type) type {
    return struct {
        const Self = @This();

        events: []const Interface.Event = &.{},
        index: usize = 0,
        listener: ?Interface.Listener = null,

        fn interface(self: *Self) Interface {
            return .{ .vptr = self, .vtable = &vtable };
        }

        fn poll(vptr: *anyopaque, out: *Interface.Event, ret_addr: usize) bool {
            _ = ret_addr;
            const self: *Self = @ptrCast(@alignCast(vptr));
            if (self.index == self.events.len) return false;
            out.* = self.events[self.index];
            self.index += 1;
            return true;
        }

        fn listen(
            vptr: *anyopaque,
            context: ?*anyopaque,
            handler: ?Interface.Handler,
            ret_addr: usize,
        ) void {
            _ = ret_addr;
            const self: *Self = @ptrCast(@alignCast(vptr));
            self.listener = if (handler) |callback| .{ .context = context, .callback = callback } else null;
        }

        const vtable: Interface.VTable = .{ .poll = poll, .listen = listen };
    };
}

fn printActions(processor: *Processor) void {
    std.debug.print(
        "  actions: left={} right={} jump={} quit={}\n",
        .{
            processor.actionOf(Action, .move_left),
            processor.actionOf(Action, .move_right),
            processor.actionOf(Action, .jump),
            processor.actionOf(Action, .quit),
        },
    );
}

pub fn main() !void {
    var map = Map.init(std.heap.page_allocator);
    defer map.deinit();

    try map.register(.{ .action = .move_left, .when = whenMoveLeft, .then = thenMoveLeft });
    try map.register(.{ .action = .move_right, .when = whenMoveRight, .then = thenMoveRight });
    try map.register(.{ .action = .jump, .when = whenJump, .then = thenJump });
    try map.register(.{ .action = .quit, .when = whenQuit, .then = thenQuit });

    var processor = Processor.init(std.heap.page_allocator);
    defer processor.deinit();
    try processor.attach(map.asMapRef(), "gameplay");
    processor.select("gameplay");

    {
        std.debug.print("frame 1: press space\n", .{});
        var events = [_]vfevents.Keyboard.Event{.{
            .key = .{ .key = .space, .state = .press, .modifiers = .{} },
        }};
        var keyboard: Mock(vfevents.Keyboard) = .{ .events = &events };
        processor.process(.{ .keyboard = keyboard.interface() });
        printActions(&processor);
    }

    {
        std.debug.print("frame 2: press A\n", .{});
        var events = [_]vfevents.Keyboard.Event{.{
            .key = .{ .key = .a, .state = .press, .modifiers = .{} },
        }};
        var keyboard: Mock(vfevents.Keyboard) = .{ .events = &events };
        processor.process(.{ .keyboard = keyboard.interface() });
        printActions(&processor);
    }

    {
        std.debug.print("frame 3: release A\n", .{});
        var events = [_]vfevents.Keyboard.Event{.{
            .key = .{ .key = .a, .state = .release, .modifiers = .{} },
        }};
        var keyboard: Mock(vfevents.Keyboard) = .{ .events = &events };
        processor.process(.{ .keyboard = keyboard.interface() });
        printActions(&processor);
    }

    {
        std.debug.print("frame 4: connect gamepad and press A\n", .{});
        var events = [_]vfevents.Gamepad.Event{
            .{ .connected = 0 },
            .{ .button = .{ .id = 0, .button = .a, .state = .press } },
        };
        var gamepad: Mock(vfevents.Gamepad) = .{ .events = &events };
        processor.process(.{ .gamepad = gamepad.interface() });
        printActions(&processor);
    }

    {
        std.debug.print("frame 5: tilt the left stick\n", .{});
        var events = [_]vfevents.Gamepad.Event{
            .{ .button = .{ .id = 0, .button = .a, .state = .release } },
            .{ .axis = .{ .id = 0, .axis = .left_x, .value = -0.75 } },
        };
        var gamepad: Mock(vfevents.Gamepad) = .{ .events = &events };
        processor.process(.{ .gamepad = gamepad.interface() });
        printActions(&processor);
    }

    {
        std.debug.print("frame 6: resize and move the mouse\n", .{});
        var window_events = [_]vfevents.Window.Event{
            .{ .resized = .{ .width = 1280, .height = 720 } },
        };
        var mouse_events = [_]vfevents.Mouse.Event{
            .{ .moved = .{ .x = 320, .y = 240 } },
            .{ .scrolled = .{ .x_offset = 0, .y_offset = 1 } },
        };
        var window: Mock(vfevents.Window) = .{ .events = &window_events };
        var mouse: Mock(vfevents.Mouse) = .{ .events = &mouse_events };
        processor.process(.{
            .window = window.interface(),
            .mouse = mouse.interface(),
        });
        const input = processor.input();
        std.debug.print(
            "  input: size={}x{} mouse=({d}, {d}) scroll={d}\n",
            .{
                input.window.width,
                input.window.height,
                input.mouse.x,
                input.mouse.y,
                input.mouse.scroll_y,
            },
        );
        printActions(&processor);
    }

    {
        std.debug.print("frame 7: press escape\n", .{});
        var events = [_]vfevents.Keyboard.Event{.{
            .key = .{ .key = .escape, .state = .press, .modifiers = .{} },
        }};
        var keyboard: Mock(vfevents.Keyboard) = .{ .events = &events };
        processor.process(.{ .keyboard = keyboard.interface() });
        printActions(&processor);
    }
}
