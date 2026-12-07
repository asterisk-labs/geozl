use std::env;
use std::path::Path;

// GEOZL_LIB_DIR is the folder with the library the linker needs, libgeozl.so,
// libgeozl.dylib or the geozl.lib import library on Windows. Without it the
// linker looks in the system paths.
fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-env-changed=GEOZL_LIB_DIR");
    if let Some(dir) = env::var_os("GEOZL_LIB_DIR") {
        let dir = Path::new(&dir);
        assert!(
            dir.is_dir(),
            "GEOZL_LIB_DIR={} is not a directory",
            dir.display()
        );
        println!("cargo:rustc-link-search=native={}", dir.display());
    }
    println!("cargo:rustc-link-lib=dylib=geozl");
}
