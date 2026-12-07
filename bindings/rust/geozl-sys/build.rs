use std::env;
use std::path::PathBuf;

fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-env-changed=GEOZL_LIB_DIR");

    // GEOZL_LIB_DIR is the folder with the library the linker needs, libgeozl.so,
    // libgeozl.dylib or the geozl.lib import library on Windows. Without it the
    // linker looks in the system paths.
    if let Some(dir) = env::var_os("GEOZL_LIB_DIR") {
        let libdir_path = PathBuf::from(dir)
            // Canonicalize the path as `rustc-link-search` requires an absolute path.
            .canonicalize()
            .expect("cannot canonicalize path");
        assert!(
            libdir_path.is_dir(),
            "GEOZL_LIB_DIR={:?} is not a directory",
            libdir_path
        );
        // This is the path to the `c` headers file.
        println!(
            "cargo:rustc-link-search=native={}",
            libdir_path.to_str().unwrap()
        );
    }

    // Tell cargo to tell rustc to link the geozl shared library.
    println!("cargo:rustc-link-lib=dylib=geozl");
}
