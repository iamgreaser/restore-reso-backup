const std = @import("std");
const log = std.log.scoped(.rrb_cli);
const rrb = @import("restore_reso_backup");
const Io = std.Io;
const KSK = rrb.KSK;

// Return codes:
// - 0 = success
// - 1 = failure
// - 2 = invalid arguments, or CLI help requested
pub fn main(init: std.process.Init) !u8 {
    const io = init.io;
    const arena = init.arena.allocator();
    const gpa = init.gpa;

    try rrb.init(arena, init);

    const args = try init.minimal.args.toSlice(arena);
    //for (args, 0..) |arg, i| log.info("arg {d}: {s}", .{ i, arg });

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
    } else if (args.len == 3 and std.mem.eql(u8, args[2], "list")) {
        // `rrb path/to/backup/dir/ list`
        try list_files(gpa, io, stdout_writer, args[1]);
        return 0;
    } else {
        var buf: [1024]u8 = undefined;
        log.err("{s}", .{KSK(.cli_err_invalid_args)});
        log.err("{s}", .{KSK(.{ .cli_usage_hint = .{ .buf = &buf, .arg0 = args[0] } })});
        return 2;
    }
}

fn show_cli_help(writer: *Io.Writer, arg0: []const u8) !void {
    // Don't forget to flush!
    defer writer.flush() catch {};

    try writer.print("{s}\n", .{KSK(.cli_usage)});
    try writer.print("  {s} --help\n", .{arg0});
    try writer.print("  {s}\n", .{arg0});
    try writer.print("    {s}\n", .{KSK(.cli_usage_show_this_help)});
    try writer.print("  {s} path/to/backup/dir/ list\n", .{arg0});
    try writer.print("    {s}\n", .{KSK(.cli_usage_list)});
    try writer.print("  {s} path/to/backup/dir/ pack R-item-id output.resonitepackage\n", .{arg0});
    try writer.print("    Reads an item from your inventory, and saves it as a .resonitepackage.\n", .{});
}

fn list_files(gpa: std.mem.Allocator, io: Io, writer: *Io.Writer, base_dir: []const u8) !void {
    // Don't forget to flush!
    defer writer.flush() catch {};

    _ = gpa;

    // Get any subdirectories that we might care about
    // We want these subdirectories:
    // - "Assets"
    // - The first thing starting with "U-"
    var base = try Io.Dir.cwd().openDir(io, base_dir, .{ .iterate = true });
    defer base.close(io);
    var opt_result_assets: ?Io.Dir = null;
    defer if (opt_result_assets) |d| d.close(io);
    var opt_result_user: ?Io.Dir = null;
    defer if (opt_result_user) |d| d.close(io);
    {
        var iter = base.iterate();
        while (try iter.next(io)) |entry| {
            if (entry.kind == .directory) {
                if (!std.mem.eql(u8, entry.name, "Assets")) {
                    if (opt_result_assets == null) {
                        opt_result_assets = try base.openDir(io, entry.name, .{});
                    }
                } else if (!std.mem.startsWith(u8, entry.name, "U-")) {
                    if (opt_result_user == null) {
                        opt_result_user = try base.openDir(io, entry.name, .{});
                    }
                }
            }
        }
    }
    const assets = &(opt_result_assets orelse {
        log.err("{s}", .{KSK(.err_could_not_find_assets_dir)});
        return error.NotFound;
    });
    const user = &(opt_result_user orelse {
        log.err("{s}", .{KSK(.err_could_not_find_user_dir)});
        return error.NotFound;
    });
    _ = .{ assets, user };
    log.warn("TODO!", .{});
}
