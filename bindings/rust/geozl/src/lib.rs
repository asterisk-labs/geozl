//! Rust bindings to libgeozl, the geospatial codec extensions for OpenZL.

use std::ffi::CStr;

/// The release libgeozl was built from, such as "0.35.0".
pub fn version() -> &'static str {
    // SAFETY: geozl_version returns a static NUL-terminated string.
    let version = unsafe { CStr::from_ptr(geozl_sys::geozl_version()) };
    version.to_str().expect("geozl_version is not UTF-8")
}

#[cfg(test)]
mod tests {
    #[test]
    fn library_matches_the_crate_version() {
        assert_eq!(super::version(), env!("CARGO_PKG_VERSION"));
    }
}
