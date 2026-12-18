The basic form of this:

resonitepackage:

- R-Main.record
- Assets/(sha256 hash)
- Metadata/(asset hash).(type)
- Variants/(asset hash)/(args)

Variants are probably optional.

Backup:

- U-(user id)/Records/R-(asset id).json
- Assets/(256-bit id)

Potential problems to investigate:

- Asset IDs in backups are not SHA-256 hashes of their contents! They could be a random number.
- (seems to be OK) Metadata is not available in a backup. If I have to generate these, I'll need to start building part of the final result sooner rather than later.
- Root records do not have a `.*son` suffix in their URL in a resonitepackage, but they do in a backup record.

Worse problems:

- Backups use `resdb://`, ResonitePackages use `packdb://`.

I'll try this, but it will result in problems and I'll need to make a native tool sooner rather than later, and I'll need to deal with Brotli + LZMA + LZ4 + the dogshit that is BSON.

jq query for which assets I need to copy:

    .assetManifest | map (.hash)

Initial testing: No, this does not work. I'll need something that can read and write BSON, can decompress LZ4 and LZMA and Brotli, and can compress Brotli.

----

Discoveries:

- `Metadata/` directory not needed.
- Normally zipped without directory entries like a noncompliant steaming pile of software.

Next things to try:

- Decompress Brotli and de-braindamage BSON from a working resonitepackage, and try loading JSON directly.
- If that works, try remapping resdb entries to packdb entries. `sed` against raw JSON, anyone?

... actually, none of those are needed *juuuust* yet... but I will need to do them eventually.

----

SUCCESS! (for now)

If the following conditions hold:

- .id is `"R-Main"`
- .assetUri starts with `"packdb:///"` and does NOT end with a `".*son"` identifier
- The root asset is Brotli-compressed BSON in a FrDT container (`"*.brson"`)

Then it can repack. BUT it uses resdb not packdb so it's not a sustainable solution yet.
