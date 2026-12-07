use std::env;
use std::fs;
use std::path::Path;

// Fails when the headers changed and src/geozl.rs was not regenerated.
// GEOZL_WRITE_BINDINGS=1 writes the new file instead.
#[test]
fn bindings_match_the_headers() {
    let crate_dir = Path::new(env!("CARGO_MANIFEST_DIR"));
    let repo = crate_dir.join("../../..");
    let generated = bindgen::Builder::default()
        .header(crate_dir.join("wrapper.h").to_str().unwrap())
        .clang_arg(format!("-I{}", repo.join("core/include").display()))
        .clang_arg(format!(
            "-I{}",
            repo.join("extern/openzl/include").display()
        ))
        .allowlist_function("geozl_version")
        .generate()
        .expect("bindgen cannot parse wrapper.h")
        .to_string();

    let path = crate_dir.join("src/geozl.rs");
    if env::var_os("GEOZL_WRITE_BINDINGS").is_some() {
        fs::write(&path, &generated).unwrap();
    }
    assert!(
        fs::read_to_string(&path).unwrap() == generated,
        "src/geozl.rs is stale, run GEOZL_WRITE_BINDINGS=1 make rust"
    );
}
