/// Unit tests on the GeoZL
/// [Graphs API](https://asterisk.coop/geozl/api-c.html#c-graphs)
use std::ffi::{CString, c_int, c_void};

use geozl_sys::{geozl_2d_graph, geozl_2d_graph_close_c, geozl_2d_graph_open_c, geozl_dtype};

#[test]
fn geozl_2d_graph_openclose() {
    let mut out = std::mem::MaybeUninit::uninit();
    let mut graph: *mut geozl_2d_graph = out.as_mut_ptr();

    let method_cstr = CString::new("planar>zigzag>pfor").unwrap();
    let array = &mut [0f64; 64];
    let errctx_cstr = CString::new("").unwrap();

    let return_code: i32 = unsafe {
        geozl_2d_graph_open_c(
            &raw mut graph,
            method_cstr.as_ptr(),
            32,                                 // width
            1,                                  // planes
            CString::new("").unwrap().as_ptr(), // error
            geozl_dtype::GEOZL_DT_F64 as i32,
            0 as c_int,                          // nodataMode
            0,                                   // nodataBits
            array.as_mut_ptr().cast::<c_void>(), // src
            64,                                  // numElts
            1,                                   // eltWidth
            errctx_cstr.as_ptr() as *mut i8,     // errCtx
            1,                                   // errCtxSize
        )
    };
    assert_eq!(return_code, 0); // ZL_ErrorCode_no_error
    unsafe { geozl_2d_graph_close_c(graph) };
}
