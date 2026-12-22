# WARNING! WARNING! WARNING! If you run a backup with ResoniteAccountDownloader and the download fails part way through, it will dump a bunch of empty files where the assets should be, and then if you attempt to update the backup, it will skip these files, and you will have a corrupt backup! Before you start deleting things, make damn sure this hasn't happened!

This will soon have a tool to take any [ResoniteAccountDownloader](https://github.com/Yellow-Dog-Man/ResoniteAccountDownloader) backup and convert it to a resonitepackage, so that it can be re-imported at will.

## Usage

This is a command line interface (CLI) tool. Point it to the base directory of a ResoniteAccountDownloader backup, and then you can get a list of all the items in your inventory.

A ResoniteAccountDownloader base directory has at least the following:

- `Assets/`
- `U-your-user-id-goes-here/`

WARNING: This can only restore items from your inventory! It cannot restore worlds yet! World orbs are not worlds!

```
  rrb --help
  rrb
    Show this help information.
  rrb path/to/backup/dir/ list
    Reads the account backup and lists everything in your inventory.
  rrb path/to/backup/dir/ pack R-item-id output.resonitepackage
    Reads an item from your inventory, and saves it as a *.resonitepackage.
```

## Building

You will need Zig 0.17.1. You may be able to get it from here: https://ziglang.org/download/

If you are using Git, don't forget to also get the submodules!

Run the following:

    zig build

and you should end up with something runnable in `zig-out/bin/` , likely `zig-out/bin/rrb.exe` for Windows or `zig-out/bin/rrb` for not-Windows.

Don't worry too much about `Makefile.packaging`. That's for building your own distributable package. That should be run on a typical Linux setup with Info-ZIP installed.

## Licence

The main source code of restore-reso-backup (rrb) is released under the Zero-Clause BSD (0BSD) licence. However, it does depend on software released under more restrictive licences:

- libbrotli (MIT)
- Zig 0.17.1 `std` module (MIT)

See LICENCE.md for the actual licence texts.

## AI disclosure

LLMs will be used to help with translation. I do know how to speak broken Japanese, and I have dictionary software on hand.

AI-assisted commits can be accepted, but you are responsible for what you commit. They will be human-verified, and I reserve the right to reject anything that's too complicated, so be considerate.
