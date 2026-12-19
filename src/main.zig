const std = @import("std");
const Io = std.Io;
const log = std.log.scoped(.rrb_cli);

const restore_reso_backup = @import("restore_reso_backup");

// Return codes:
// - 0 = success
// - 1 = failure
// - 2 = invalid arguments, or CLI help requested
pub fn main(init: std.process.Init) !u8 {
    const io = init.io;
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    for (args, 0..) |arg, i| {
        log.info("arg {d}: {s}", .{ i, arg });
    }

    var stdout_writer_backing: [1024]u8 = undefined;
    var stdout_writer_obj = Io.File.stdout().writer(io, &stdout_writer_backing);
    const stdout_writer = &stdout_writer_obj.interface;
    if (args.len == 1) {
        // `rrb`
        try show_cli_help(stdout_writer, args[0]);
        return 2;
    } else if (args.len == 2 and std.mem.eql(u8, args[1], "--help")) {
        // `rrb --help`
        try show_cli_help(stdout_writer, args[0]);
        return 2;
    } else {
        log.err("invalid command line arguments", .{});
        log.err("for help, run: {s} --help", .{args[0]});
        return 2;
    }
}

fn show_cli_help(writer: *Io.Writer, arg0: []const u8) !void {
    // Don't forget to flush!
    defer writer.flush() catch {};

    try writer.print("usage:\n", .{});
    try writer.print("  {s} --help\n", .{arg0});
    try writer.print("  {s}\n", .{arg0});
    try writer.print("    Shows this help.\n", .{});
    try writer.print("  {s} path/to/backup/dir/ list\n", .{arg0});
    try writer.print("  {s} path/to/backup/dir/\n", .{arg0});
    try writer.print("    Reads the account backup and lists everything in your inventory.\n", .{});
    try writer.print("  {s} path/to/backup/dir/ pack R-item-d output.resonitepackage\n", .{arg0});
    try writer.print("    Reads an item from your inventory, and saves it as a .resonitepackage.\n", .{});
}
