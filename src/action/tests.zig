const std = @import("std");

const action_map_type = @import("ActionMap.zig");
const event_source_type = @import("../device/EventSource.zig");
const event_type = @import("../device/Event.zig");
const processor_type = @import("Processor.zig");

const Event = event_type.Event;
const EventSource = event_source_type;
const Processor = processor_type.Processor;

const MockEvents = struct {
    events: [4]Event = undefined,
    index: usize = 0,
    len: usize = 0,

    fn interface(self: *@This()) EventSource {
        return .{ .vptr = self, .vtable = &vtable };
    }

    fn mockPoll(vptr: *anyopaque, out: *Event, ret_addr: usize) bool {
        _ = ret_addr;
        const self: *@This() = @ptrCast(@alignCast(vptr));
        if (self.index == self.len) return false;
        out.* = self.events[self.index];
        self.index += 1;
        return true;
    }

    fn mockListen(
        vptr: *anyopaque,
        context: ?*anyopaque,
        handler: ?EventSource.Handler,
        ret_addr: usize,
    ) void {
        _ = vptr;
        _ = context;
        _ = handler;
        _ = ret_addr;
    }

    const vtable: EventSource.VTable = .{ .poll = mockPoll, .listen = mockListen };
};

test "processor evaluates actions in registration order" {
    const Action = enum { jump, run };
    const Map = action_map_type.ActionMap(Action);

    const Context = struct {
        order: [2]Action = undefined,
        len: usize = 0,
    };

    const callbacks = struct {
        fn whenSpace(context: ?*anyopaque, processor: *Processor) bool {
            _ = context;
            return processor.input().keyboard.wasPressed(.space);
        }

        fn recordRun(context: ?*anyopaque, processor: *Processor) void {
            _ = processor;
            const state: *Context = @ptrCast(@alignCast(context.?));
            state.order[state.len] = .run;
            state.len += 1;
        }

        fn recordJump(context: ?*anyopaque, processor: *Processor) void {
            _ = processor;
            const state: *Context = @ptrCast(@alignCast(context.?));
            state.order[state.len] = .jump;
            state.len += 1;
        }
    };

    var context: Context = .{};
    var map = Map.init(std.testing.allocator);
    defer map.deinit();
    try map.register(.{
        .action = .run,
        .when = callbacks.whenSpace,
        .then = callbacks.recordRun,
        .context = &context,
    });
    try map.register(.{
        .action = .jump,
        .when = callbacks.whenSpace,
        .then = callbacks.recordJump,
        .context = &context,
    });

    var processor = Processor.init(std.testing.allocator);
    defer processor.deinit();
    try processor.attach(map.asMapRef(), "gameplay");
    processor.select("gameplay");

    var source: MockEvents = .{};
    source.events[0] = .{ .keyboard = .{ .key = .{
        .key = .space,
        .state = .press,
        .modifiers = .{},
    } } };
    source.len = 1;

    processor.process(source.interface());

    try std.testing.expect(processor.action("jump"));
    try std.testing.expect(processor.actionOf(Action, .jump));
    try std.testing.expect(processor.action("run"));
    try std.testing.expectEqual(@as(usize, 2), context.len);
    try std.testing.expectEqual(Action.run, context.order[0]);
    try std.testing.expectEqual(Action.jump, context.order[1]);

    source.index = 0;
    source.len = 0;
    processor.process(source.interface());
    try std.testing.expect(!processor.action("jump"));
    try std.testing.expect(!processor.action("run"));
    try std.testing.expect(!processor.action("unknown"));
}

test "processor supports maps with different action enums" {
    const GameAction = enum { jump, run };
    const MenuAction = enum { resume_game, quit };

    const callbacks = struct {
        fn always(context: ?*anyopaque, processor: *Processor) bool {
            _ = context;
            _ = processor;
            return true;
        }
    };

    var game_map = action_map_type.ActionMap(GameAction).init(std.testing.allocator);
    defer game_map.deinit();
    try game_map.register(.{ .action = .jump, .when = callbacks.always });
    try game_map.register(.{ .action = .run, .when = callbacks.always });

    var menu_map = action_map_type.ActionMap(MenuAction).init(std.testing.allocator);
    defer menu_map.deinit();
    try menu_map.register(.{ .action = .resume_game, .when = callbacks.always });
    try menu_map.register(.{ .action = .quit, .when = callbacks.always });

    var processor = Processor.init(std.testing.allocator);
    defer processor.deinit();
    try processor.attach(game_map.asMapRef(), "game");
    try processor.attach(menu_map.asMapRef(), "menu");

    processor.select("game");
    processor.process(null);
    try std.testing.expect(processor.action("jump"));
    try std.testing.expect(processor.action("run"));
    try std.testing.expect(!processor.action("resume_game"));
    try std.testing.expectEqualStrings("game", processor.activeMapName().?);

    processor.select("menu");
    try std.testing.expect(!processor.action("jump"));
    processor.process(null);
    try std.testing.expect(!processor.action("jump"));
    try std.testing.expect(processor.action("resume_game"));
    try std.testing.expect(processor.action("quit"));
    try std.testing.expect(!processor.action("run"));
    try std.testing.expectEqualStrings("menu", processor.activeMapName().?);

    try std.testing.expect(processor.detach("menu"));
    try std.testing.expect(processor.activeMapName() == null);
    try std.testing.expect(!processor.action("resume_game"));
    try std.testing.expect(processor.detach("game"));
    try std.testing.expect(!processor.detach("game"));
}
