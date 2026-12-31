//! Win32 GUI interface.
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui);
const Io = std.Io;

const C = @import("C");

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;
const record_t = rrb.record_t;
const record_uri_t = rrb.record_uri_t;

pub const wcls_t = @import("win32_gui/wcls_t.zig").wcls_t_fn;
pub const special_styles = @import("win32_gui/special_styles.zig");
pub const controls = @import("win32_gui/controls.zig");
pub const hwnd_t = @import("win32_gui/hwnd_t.zig");

pub var win32_instance: C.HMODULE = undefined;

// Standard VGA 4bpp palette for icons
// ... not sure if I'll need this right now? Mostly for reference just in case I have to put something together in GIMP or something.
pub const pal4bit = &[_]u8{
    0x00, 0x00, 0x00, 0x00, // col 0x0
    0x00, 0x00, 0x80, 0x00, // col 0x1
    0x00, 0x80, 0x00, 0x00, // col 0x2
    0x00, 0x80, 0x80, 0x00, // col 0x3
    0x80, 0x00, 0x00, 0x00, // col 0x4
    0x80, 0x00, 0x80, 0x00, // col 0x5
    0x80, 0x80, 0x00, 0x00, // col 0x6
    0x80, 0x80, 0x80, 0x00, // col 0x7
    0xC0, 0xC0, 0xC0, 0x00, // col 0x8
    0x00, 0x00, 0xFF, 0x00, // col 0x9
    0x00, 0xFF, 0x00, 0x00, // col 0xA
    0x00, 0xFF, 0xFF, 0x00, // col 0xB
    0xFF, 0x00, 0x00, 0x00, // col 0xC
    0xFF, 0x00, 0xFF, 0x00, // col 0xD
    0xFF, 0xFF, 0x00, 0x00, // col 0xE
    0xFF, 0xFF, 0xFF, 0x00, // col 0xF
};

pub const main_wnd_extra_t = struct {
    dummy: u32 = 0,
};
var main_cls: wcls_t(.{}, .{
    .name = "rrb-main",
    .style = .{
        .hredraw = true,
        .vredraw = true,
        .bytealign = .client,
    },
    .wnd_style = .{
        .main = .overlapped,
        .frame = .caption,
        .sysmenu = true,
        .thickframe = true,
        .split0 = .{ .window = .{
            .minimizebox = true,
            .maximizebox = true,
        } },
    },
    .wndproc = main_wndproc,
    .wnd_extra_t = main_wnd_extra_t,
}) = .{};
var main_hwnd: hwnd_t = .{ .handle = null };

pub var shared_gpa: std.mem.Allocator = undefined;

var main_backup: ?rrb.backup_t = null;

// Work around Zig pointer pedantry
extern fn LoadIconW(C.HINSTANCE, usize) C.HICON;

pub fn run_gui(init: std.process.Init, initial_base_path: ?[]const u8) !u8 {
    shared_gpa = init.gpa;

    log.debug("initial_base_path = \"{s}\"", .{initial_base_path orelse "(null)"});

    win32_instance = C.GetModuleHandleW(null) orelse return show_error(error.StartupFailed, "Could not get module handle", .{});

    C.InitCommonControls();

    // There is a "proper" way to load icons. However, this is not guaranteed, and we are forced to use defaults in this case.
    // These are "illegal". They have been for over 30 years. Microslop has not provided an interface for the past 30 years. If Microslop decides to break this, it's their bug, not ours.
    const lib_shell32 = C.LoadLibraryW(&rrb.UTF16Z("shell32.dll")) orelse return show_error(error.StartupFailed, "Could not load SHELL32.DLL", .{});
    // Folders: %SystemRoot%\\system32\\shell32.dll,3 (3 is closed, 4 is open)
    // Icon index 3 is a closed folder, but that one looks like crap in Wine so go with icon index 4 instead which looks less crap
    const ico_folder = LoadIconW(lib_shell32, 4) orelse return show_error(error.StartupFailed, "Could not load folder icon", .{});
    defer _ = C.DestroyIcon(ico_folder);
    // Icon index 2 is a rich text file
    const ico_file = LoadIconW(lib_shell32, 2) orelse return show_error(error.StartupFailed, "Could not load folder icon", .{});
    defer _ = C.DestroyIcon(ico_file);

    // DEFAULT_GUI_FONT: "Windows 95 only", but probably also supported by NT 5, AKA 2000?
    // ANSI_VAR_FONT doesn't seem to have CJK glyphs, even on a Japanese or Korean install?
    // TODO: Find some better fonts than this crap, because on an English install, these fonts don't have CJK glyphs!
    const main_font = C.GetStockObject(C.DEFAULT_GUI_FONT) orelse C.GetStockObject(C.ANSI_VAR_FONT) orelse return show_error(error.StartupFailed, "Could not get system fonts", .{});

    try main_cls.init(.{});
    defer main_cls.deinit();

    // Create an image list for inventory icons
    // ILC_COLOR means ILC_COLOR4, and looks bad in Wine, so we'll use ILC_COLORDDB instead.
    const il_large = C.ImageList_Create(
        C.GetSystemMetrics(C.SM_CXICON),
        C.GetSystemMetrics(C.SM_CYICON),
        C.ILC_MASK | C.ILC_COLORDDB,
        1,
        1,
    ) orelse return show_error(error.StartupFailed, "Could not create large image list for list view", .{});
    defer _ = C.ImageList_Destroy(il_large);
    const il_small = C.ImageList_Create(
        C.GetSystemMetrics(C.SM_CXSMICON),
        C.GetSystemMetrics(C.SM_CYSMICON),
        C.ILC_MASK | C.ILC_COLORDDB,
        1,
        1,
    ) orelse return show_error(error.StartupFailed, "Could not create small image list for list view", .{});
    defer _ = C.ImageList_Destroy(il_small);

    const i_file = C.ImageList_ReplaceIcon(il_large, -1, ico_file);
    if (i_file < 0) return show_error(error.StartupFailed, "Could not add icon to large list", .{});
    if (C.ImageList_ReplaceIcon(il_small, i_file, ico_file) < 0) return show_error(error.StartupFailed, "Could not add icon to small list", .{});

    const i_folder = C.ImageList_ReplaceIcon(il_large, -1, ico_folder);
    if (i_folder < 0) return show_error(error.StartupFailed, "Could not add icon to large list", .{});
    if (C.ImageList_ReplaceIcon(il_small, i_folder, ico_folder) < 0) return show_error(error.StartupFailed, "Could not add icon to small list", .{});

    // Create our main window
    var main_wnd_extra: main_wnd_extra_t = .{
        //
    };
    main_hwnd = try main_cls.create_window(.{
        //
        .parent = .none,
        .title = &rrb.UTF16Z("restore-reso-backup"),
        .xlen = 480,
        .ylen = 360,
        .param = &main_wnd_extra,
    });
    defer main_hwnd.destroy();

    {
        // Get a DC so we can compute text metrics
        const dc = C.GetDC(null) orelse return show_error(error.StartupFailed, "Could not get DC for text metrics", .{});
        defer _ = C.ReleaseDC(null, dc);
        const old_font = C.SelectObject(dc, main_font);
        if (@intFromPtr(old_font) == C.GDI_ERROR or old_font == null) return show_error(error.StartupFailed, "Could not set font for text metrics", .{});
        defer _ = C.SelectObject(dc, old_font);
    }

    const item_wnd = try controls.cc_listview_cls.create_window(.{
        .parent = main_hwnd,
        .x = 0,
        .y = 0,
        .xlen = 480,
        .ylen = 360,
        .title = null,
    });
    _ = C.SendMessageW(item_wnd.handle, C.WM_SETFONT, @intFromPtr(main_font), C.MAKELPARAM(C.TRUE, 0));
    _ = C.SendMessageW(item_wnd.handle, C.LVM_SETIMAGELIST, C.LVSIL_NORMAL, @bitCast(@intFromPtr(il_large)));
    _ = C.SendMessageW(item_wnd.handle, C.LVM_SETIMAGELIST, C.LVSIL_SMALL, @bitCast(@intFromPtr(il_small)));
    try main_hwnd.set_visible(true);

    // Load backup
    // TODO: Run this in the background!
    defer if (main_backup) |*backup| backup.close();
    if (initial_base_path) |base_path| {
        main_backup = try rrb.backup_t.open(shared_gpa, init.io, base_path);
        try main_backup.?.init_asset_lengths();
        try main_backup.?.init_record_list();

        // Create some items
        var next_idx: usize = 0;
        each_entry: for (main_backup.?.record_list.items) |*record| {
            if (!(record.d.path != null and std.mem.startsWith(u8, record.d.path.?, "Inventory"))) {
                continue :each_entry;
            }
            // Currently, only objects are supported.
            if (record.d.recordType != .object and record.d.recordType != .directory) {
                continue :each_entry;
            }

            const label_text = try std.unicode.utf8ToUtf16LeAllocZ(shared_gpa, record.d.name.?);
            defer shared_gpa.free(label_text);
            var item: C.LV_ITEMW = .{
                .mask = C.LVIF_TEXT | C.LVIF_IMAGE | C.LVIF_STATE | C.LVIF_PARAM,
                .iItem = 0,
                .iSubItem = 0,
                .state = 0,
                .stateMask = 0,
                .pszText = @constCast(label_text),
                .cchTextMax = 0,
                .iImage = switch (record.d.recordType) {
                    .object => i_file,
                    .directory => i_folder,
                    else => @panic("This record type should not be added as an item (should be checked before, but somehow something slipped through)!"),
                },
                .lParam = 0,
                .iIndent = 0,
                .iGroupId = 0,
                .cColumns = 0,
                .puColumns = null,
                .piColFmt = null,
                .iGroup = 0,
            };
            item.iItem = @intCast(next_idx);
            _ = C.SendMessageW(item_wnd.handle, C.LVM_INSERTITEMW, 0, @bitCast(@intFromPtr(&item)));
            next_idx += 1;
        }
    }

    while (true) {
        var msg: C.MSG = undefined;
        switch (C.GetMessageW(&msg, null, 0, 0)) {
            // TRUE = not WM_QUIT
            C.TRUE => {},

            // FALSE = WM_QUIT
            C.FALSE => return 0,

            // -1 = error, but let's catch everything
            else => return show_error(error.GetMessageFailed, "GetMessage() failed", .{}),
        }
        _ = C.TranslateMessage(&msg);
        _ = C.DispatchMessageW(&msg);
    }
}

pub fn show_error(comptime e: anytype, comptime msg: []const u8, args: anytype) @TypeOf(e) {
    log.err(msg, args);
    const fmt_str_8: ?[:0]u8 = shared_gpa.printSentinel(msg, args, 0) catch null;
    defer if (fmt_str_8) |p| shared_gpa.free(p);
    const fmt_str_16: ?[:0]u16 = std.unicode.wtf8ToWtf16LeAllocZ(shared_gpa, fmt_str_8 orelse "(error rendering error message)") catch null;
    defer if (fmt_str_16) |p| shared_gpa.free(p);
    _ = C.MessageBoxW(
        main_hwnd.handle,
        fmt_str_16 orelse &rrb.UTF16Z("(error converting error message)"),
        &rrb.UTF16Z("restore-reso-backup"),
        C.MB_OK | C.MB_ICONHAND,
    );
    return e;
}

fn main_wndproc(hwnd: C.HWND, umsg: C.UINT, wparam: C.WPARAM, lparam: C.LPARAM) callconv(.c) C.LRESULT {
    return switch (umsg) {
        C.WM_CREATE => {
            const cs: *C.CREATESTRUCT = @as(?*C.CREATESTRUCT, @ptrFromInt(@as(usize, @bitCast(lparam)))) orelse return -1;
            const we = @as(?*main_wnd_extra_t, @ptrCast(@alignCast(cs.lpCreateParams))) orelse return -1;
            log.debug("WM_CREATE main {*}", .{we});
            return 0;
        },
        C.WM_DESTROY => {
            C.PostQuitMessage(0);
            return 0;
        },
        else => C.DefWindowProcW(hwnd, umsg, wparam, lparam),
    };
}
