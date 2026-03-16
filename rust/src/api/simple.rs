use flutter_rust_bridge::frb;

struct Pixel {
    r: u8,
    g: u8,
    b: u8,
}

#[flutter_rust_bridge::frb(sync)]
pub fn get_pixel_map(
    y_plane: Vec<u8>,
    width: i32,
    height: i32,
    stride: i32,
    block_size: i32,
) -> Vec<u32> {
    let b_size = block_size as usize;
    let w = width as usize;
    let h = height as usize;
    let s = stride as usize;

    let mut color_map = Vec::new();

    // Duyệt theo block để lấy màu đại diện
    for y in (0..h).step_by(b_size) {
        for x in (0..w).step_by(b_size) {
            // Công thức chuẩn để lấy pixel có tính đến Stride
            let idx = y * s + x;
            if idx < y_plane.len() {
                let g = y_plane[idx];
                // Chuyển sang mã màu ARGB (0xFFRRGGBB)
                let color = 0xFF000000 | ((g as u32) << 16) | ((g as u32) << 8) | (g as u32);
                color_map.push(color);
            }
        }
    }
    color_map
}

#[flutter_rust_bridge::frb(sync)]
pub fn get_full_camera_image(
    y_plane: Vec<u8>,
    u_plane: Vec<u8>,
    v_plane: Vec<u8>,
    width: i32,
    height: i32,
    y_stride: i32,
    uv_stride: i32,
    uv_pixel_stride: i32,
) -> Vec<u8> {
    let w = width as usize;
    let h = height as usize;
    let mut rgba = vec![0u8; w * h * 4];

    for y in 0..h {
        for x in 0..w {
            let y_idx = y * (y_stride as usize) + x;
            let uv_idx = (y / 2) * (uv_stride as usize) + (x / 2) * (uv_pixel_stride as usize);

            let py = y_plane[y_idx] as f32;
            let pu = u_plane[uv_idx] as f32 - 128.0;
            let pv = v_plane[uv_idx] as f32 - 128.0;

            // Công thức chuyển đổi YUV sang RGB chuẩn
            let r = (py + 1.370705 * pv).clamp(0.0, 255.0) as u8;
            let g = (py - 0.337633 * pu - 0.698001 * pv).clamp(0.0, 255.0) as u8;
            let b = (py + 1.732446 * pu).clamp(0.0, 255.0) as u8;

            let out_idx = (y * w + x) * 4;
            rgba[out_idx] = r;
            rgba[out_idx + 1] = g;
            rgba[out_idx + 2] = b;
            rgba[out_idx + 3] = 255;
        }
    }
    rgba
}

#[flutter_rust_bridge::frb(sync)] // Synchronous mode for simplicity of the demo
pub fn greet(name: String) -> String {
    format!("Hello, {name}!")
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    // Default utilities - feel free to customize
    flutter_rust_bridge::setup_default_user_utils();
}
