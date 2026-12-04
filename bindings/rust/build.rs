use std::env;
use std::path::PathBuf;

fn main() {
    // Tell cargo to tell rustc to link the geozl shared library.
    println!("cargo:rustc-link-lib=geozl");

    let bindings = bindgen::Builder::default()
        // The input header we would like to generate bindings for.
        .header("wrapper.h")
        .clang_arg("-I../../core/include") // Path to geozl/*.h files
        .clang_arg("-I../../extern/openzl/include") // Path to openzl/*.h files
        // Tell cargo to invalidate the built crate whenever any of the included header
        // files changed.
        .parse_callbacks(Box::new(bindgen::CargoCallbacks::new()))
        // Only allow certain functions to have Rust bindings generated for
        // https://docs.rs/bindgen/0.73.2/bindgen/struct.Builder.html#method.allowlist_function
        .allowlist_function("geozl_version")
        // Finish the builder and generate the bindings.
        .generate()
        // Unwrap the Result and panic on failure.
        .expect("Unable to generate bindings");

    // Write the bindings to the $OUT_DIR/bindings.rs file.
    let out_path = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    bindings
        .write_to_file(out_path.join("src/geozl.rs"))
        .expect("Couldn't write bindings!");
}
