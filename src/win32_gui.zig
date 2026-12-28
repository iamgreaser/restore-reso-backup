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
pub const hwnd_t = @import("win32_gui/hwnd_t.zig");

pub var win32_instance: C.HMODULE = undefined;

const bi_frame_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.static_style_t,
}, .{
    .name = "STATIC",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .etchedframe,
            .noprefix = true,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

const bi_group_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.button_style_t,
}, .{
    .name = "BUTTON",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .groupbox,
            .text_type = .text,
            .text_halign = .left,
            .text_valign = .vcenter,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

const bi_pushbutton_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.button_style_t,
}, .{
    .name = "BUTTON",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .pushbutton,
            .text_type = .text,
            .text_halign = .center,
            .text_valign = .vcenter,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

const bi_radio_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.button_style_t,
}, .{
    .name = "BUTTON",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .autoradiobutton,
            .text_type = .text,
            .text_halign = .left,
            .text_valign = .vcenter,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

const bi_text_left_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.static_style_t,
}, .{
    .name = "STATIC",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .left,
            .noprefix = true,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});
const bi_text_center_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.static_style_t,
}, .{
    .name = "STATIC",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .center,
            .noprefix = true,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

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

pub fn run_gui(init: std.process.Init, initial_dir_path: ?[]const u8) !u8 {
    shared_gpa = init.gpa;

    log.debug("initial_dir_path = \"{s}\"", .{initial_dir_path orelse "(null)"});

    win32_instance = C.GetModuleHandleW(null) orelse return show_error(error.StartupFailed, "Could not get module handle", .{});

    // DEFAULT_GUI_FONT: "Windows 95 only", but probably also supported by NT 5, AKA 2000?
    // ANSI_VAR_FONT doesn't seem to have CJK glyphs, even on a Japanese or Korean install?
    // TODO: Find some better fonts than this crap, because on an English install, these fonts don't have CJK glyphs!
    const main_font = C.GetStockObject(C.DEFAULT_GUI_FONT) orelse C.GetStockObject(C.ANSI_VAR_FONT) orelse return show_error(error.StartupFailed, "Could not get system fonts", .{});

    try main_cls.init(.{});
    defer main_cls.deinit();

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

        {
            const wnd = try bi_text_center_cls.create_window(.{
                .parent = main_hwnd,
                .x = 0,
                .y = 0,
                .xlen = 480,
                .ylen = 360,
                .title = &rrb.UTF16Z("unti\nうんち"),
            });
            _ = C.SendMessageW(wnd.handle, C.WM_SETFONT, @intFromPtr(main_font), C.MAKELPARAM(C.TRUE, 0));
        }

        {
            const box_wnd = try bi_group_cls.create_window(.{
                .parent = main_hwnd,
                .x = 20,
                .y = 50,
                .xlen = 480 / 2 - 20 * 2,
                .ylen = 20 * 4 + 20 * 2,
                .title = &rrb.UTF16Z("Do you have buttons?"),
            });
            _ = C.SendMessageW(box_wnd.handle, C.WM_SETFONT, @intFromPtr(main_font), C.MAKELPARAM(C.TRUE, 0));

            inline for (&[_][]const u8{
                "Yes",
                "No",
                "Maybe",
                "But what about",
            }, 0..) |ct_str_8, i| {
                const wnd = try bi_radio_cls.create_window(.{
                    .parent = box_wnd,
                    .x = 20,
                    .y = 20 + 20 * i,
                    .xlen = (480 / 2 - 20 * 2) - 20 * 2,
                    .ylen = 20,
                    .title = &rrb.UTF16Z(ct_str_8),
                });
                _ = C.SendMessageW(wnd.handle, C.WM_SETFONT, @intFromPtr(main_font), C.MAKELPARAM(C.TRUE, 0));
                if (i == 3) _ = C.SendMessageW(wnd.handle, C.BM_SETCHECK, C.BST_CHECKED, 0);
            }
        }

        {
            const box_wnd = try bi_group_cls.create_window(.{
                .parent = main_hwnd,
                .x = 480 - (20 + (480 / 2 - 20 * 2)),
                .y = 50,
                .xlen = 480 / 2 - 20 * 2,
                .ylen = 20 * 4 + 20 * 2,
                .title = &rrb.UTF16Z("Do you have groups?"),
            });
            _ = C.SendMessageW(box_wnd.handle, C.WM_SETFONT, @intFromPtr(main_font), C.MAKELPARAM(C.TRUE, 0));

            inline for (&[_][]const u8{
                "Yes",
                "No",
                "Maybe",
                "But what about",
            }, 0..) |ct_str_8, i| {
                const wnd = try bi_radio_cls.create_window(.{
                    .parent = box_wnd,
                    .x = 20,
                    .y = 20 + 20 * i,
                    .xlen = (480 / 2 - 20 * 2) - 20 * 2,
                    .ylen = 20,
                    .title = &rrb.UTF16Z(ct_str_8),
                });
                _ = C.SendMessageW(wnd.handle, C.WM_SETFONT, @intFromPtr(main_font), C.MAKELPARAM(C.TRUE, 0));
                if (i == 0) _ = C.SendMessageW(wnd.handle, C.BM_SETCHECK, C.BST_CHECKED, 0);
            }
        }

        {
            const wnd = try bi_pushbutton_cls.create_window(.{
                .parent = main_hwnd,
                .x = 480 - 100,
                .y = 360 - 50,
                .xlen = 100,
                .ylen = 50,
                .title = &rrb.UTF16Z("lol草"),
            });
            _ = C.SendMessageW(wnd.handle, C.WM_SETFONT, @intFromPtr(main_font), C.MAKELPARAM(C.TRUE, 0));
        }
    }
    try main_hwnd.set_visible(true);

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
