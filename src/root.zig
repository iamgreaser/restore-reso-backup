//! By convention, root.zig is the root source file when making a package.
const std = @import("std");
const log = std.log.scoped(.rrb_lib);
const Io = std.Io;

const ksk_module = @import("ksk.zig");
pub const KSK = ksk_module.KSK;

pub fn init(arena: std.mem.Allocator, proc_init: std.process.Init) !void {
    try ksk_module.init_locale(arena, proc_init);
}
