const std = @import("std");
const Translator = @import("translate_c").Translator;

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const translate_c = b.dependency("translate_c", .{});
    const c_libs: Translator = .init(translate_c, .{
        .c_source_file = b.path("src/c_includes.h"),
        .target = target,
        .optimize = optimize,
    });
    if (target.result.os.tag == .windows) {
        c_libs.defineCMacro("USE_WINDOWS_H", null);
        c_libs.mod.linkSystemLibrary("comctl32", .{});
        c_libs.mod.linkSystemLibrary("gdi32", .{});
    }
    c_libs.addIncludePath(b.path("3rdparty/brotli/c/include"));
    c_libs.mod.addIncludePath(b.path("3rdparty/brotli/c/include"));
    c_libs.mod.addIncludePath(b.path("3rdparty/brotli/c"));
    c_libs.mod.addCSourceFiles(.{
        .root = b.path("3rdparty/brotli/c/common"),
        .files = &.{
            "dictionary.c",
            "transform.c",
            "context.c",
            "shared_dictionary.c",
            "platform.c",
            "constants.c",
        },
    });
    c_libs.mod.addCSourceFiles(.{
        .root = b.path("3rdparty/brotli/c/dec"),
        .files = &.{
            // decoder
            "decode.c",
            "huffman.c",
            "bit_reader.c",
            "prefix.c",
            "dec_static_init.c",
            "state.c",
        },
    });
    c_libs.mod.addCSourceFiles(.{
        .root = b.path("3rdparty/brotli/c/enc"),
        .files = &.{
            // encoder
            "block_splitter.c",
            "utf8_util.c",
            "dictionary_hash.c",
            "memory.c",
            "cluster.c",
            "compress_fragment_two_pass.c",
            "encoder_dict.c",
            "metablock.c",
            "literal_cost.c",
            "command.c",
            "backward_references_hq.c",
            "histogram.c",
            "compress_fragment.c",
            "encode.c",
            "enc_static_init.c",
            "compound_dictionary.c",
            "static_dict.c",
            "static_dict_lut.c",
            "bit_cost.c",
            "brotli_bit_stream.c",
            "entropy_encode.c",
            "fast_log.c",
            "backward_references.c",
        },
    });

    const mod = b.addModule("restore_reso_backup", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .imports = &.{
            .{ .name = "C", .module = c_libs.mod },
        },
    });
    const exe = b.addExecutable(.{
        .name = "rrb",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "restore_reso_backup", .module = mod },
                .{ .name = "C", .module = c_libs.mod },
            },
        }),
    });
    b.installArtifact(exe);

    const mod_tests = b.addTest(.{
        .root_module = mod,
    });
    const run_mod_tests = b.addRunArtifact(mod_tests);
    const exe_tests = b.addTest(.{
        .root_module = exe.root_module,
    });
    const run_exe_tests = b.addRunArtifact(exe_tests);
    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
    test_step.dependOn(&run_exe_tests.step);

    {
        const beep_when_done = b.step("all-beep", "Do everything and beep when done (needs SoX `play` command)");
        const beep_when_done_cmd = b.addSystemCommand(&.{ "play", "-q", "-n", "-c1", "-r44100", "synth", "sin", "1000", "0.1", "trim", "0", "0.1", "gain", "-6" });
        beep_when_done.dependOn(&beep_when_done_cmd.step);
        beep_when_done_cmd.step.dependOn(test_step);
        beep_when_done_cmd.step.dependOn(b.default_step);
    }

    {
        const beep_when_done = b.step("build-beep", "Build (no tests) and beep when done (needs SoX `play` command)");
        const beep_when_done_cmd = b.addSystemCommand(&.{ "play", "-q", "-n", "-c1", "-r44100", "synth", "sin", "1000", "0.1", "trim", "0", "0.1", "gain", "-6" });
        beep_when_done.dependOn(&beep_when_done_cmd.step);
        beep_when_done_cmd.step.dependOn(b.default_step);
    }
}
