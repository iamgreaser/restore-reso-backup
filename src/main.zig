const std = @import("std");
const Io = std.Io;
const log = std.log.scoped(.rrb_cli);

const restore_reso_backup = @import("restore_reso_backup");

pub fn main(init: std.process.Init) !void {
    const arena: std.mem.Allocator = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    for (args, 0..) |arg, i| {
        log.info("arg {d}: {s}", .{ i, arg });
    }
}
