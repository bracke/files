# Agent Instructions

Use Ada 2022 for automation, including builds, tests, fixture generators,
benchmarks, release checks and CI helpers. Do not create, generate, restore
or run scripts. This includes temporary wrappers and inline interpreter
commands. Use the existing compiled tools and pass arguments directly.
If a tool is missing, implement it in Ada and document how to build and
test it. Keep test inputs as data and use compiled helpers for executable
fixtures. Keep script syntax samples confined to parser input.

**Test fixtures**

Use plain data for permission, executable lookup and metadata tests. Use
the compiled companions in `tests/tests.gpr` when a test launches a program.
Build the complete test project so `output_descriptors` sits beside `tests`.
The Linux print-preview test uses it to detect inherited pipe descriptors.

This repository requires Alire GNAT 15. The development, release, tests and tools
manifests pin `gnat_native = "=15.2.1"`.

Do not run plain system `gnat*`, `gnatmake`, `gnatls`, `gnatprove`, or
`gprbuild` in this workspace. Use `alr exec -- ...` for compiler and builder
commands.

Preferred validation:

```sh
alr exec -- gnatls --version
alr build
(cd tests && alr test)   # the suite lives here; `alr test` at the root runs none
(cd tools && alr build)  # builds check_all, cldr_to_catalog and release_check
tools/bin/release_check
tools/bin/outdated_pins  # which sibling projects CI builds at an old revision
tools/bin/check_all
```

For changes affecting thumbnails, Quick Look, image decoding or font previews,
run `bin/files tests/testfiles` from the repository root and compare the relevant
samples with the [expected results](tests/testfiles/README.md).
