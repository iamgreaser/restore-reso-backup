//! By convention, root.zig is the root source file when making a package.
const std = @import("std");
const Io = std.Io;
const log = std.log.scoped(.rrb_lib);
