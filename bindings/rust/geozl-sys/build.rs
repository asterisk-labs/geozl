use std::env;
use std::path::PathBuf;

fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-env-changed=GEOZL_LIB_DIR");
    println!("cargo:rerun-if-env-changed=GEOZL_WRITE_BINDINGS");

    // GEOZL_LIB_DIR is the folder with the library the linker needs, libgeozl.so,
    // libgeozl.dylib or geozl.lib. Without it the linker looks in the system paths.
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

    // Skip bindings generation unless GEOZL_WRITE_BINDINGS is set
    if std::env::var("GEOZL_WRITE_BINDINGS").is_err() {
        return;
    }

    let bindings = bindgen::Builder::default()
        // The input header we would like to generate bindings for.
        .header("wrapper.h")
        .clang_arg("-I../../../core/include") // Path to geozl/*.h files
        .clang_arg("-I../../../extern/openzl/include") // Path to openzl/*.h files
        // Tell cargo to invalidate the built crate whenever any of the included header
        // files changed.
        .parse_callbacks(Box::new(bindgen::CargoCallbacks::new()))
        // Only allow certain functions to have Rust bindings generated for
        // https://docs.rs/bindgen/0.73.2/bindgen/struct.Builder.html#method.allowlist_function
        .allowlist_function("geozl_2d_graph_close_c")
        .allowlist_function("geozl_2d_graph_open_c")
        .allowlist_function("geozl_version")
        .allowlist_type("geozl_dtype")
        // https://mdaverde.com/posts/rust-bindgen-enum/
        .rustified_enum("geozl_dtype")
        // Finish the builder and generate the bindings.
        .generate()
        // Unwrap the Result and panic on failure.
        .expect("Unable to generate bindings");

    // Write the bindings to the $CARGO_MANIFEST_DIR/src/geozl.rs file.
    let out_path = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    bindings
        .write_to_file(out_path.join("src/geozl.rs"))
        .expect("Couldn't write bindings!");
}
