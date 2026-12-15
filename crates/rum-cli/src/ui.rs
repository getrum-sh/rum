//! Lightweight, dependency-free terminal styling and uv-style progress presentation.
//!
//! Automatically honors `NO_COLOR` and non-interactive TTYs (CI/piped stdout).

use std::io::IsTerminal;
use std::sync::atomic::{AtomicBool, Ordering};

static FORCE_NO_COLOR: AtomicBool = AtomicBool::new(false);

pub fn init_color() {
    let no_color = std::env::var_os("NO_COLOR").is_some() || !std::io::stdout().is_terminal();
    FORCE_NO_COLOR.store(no_color, Ordering::Relaxed);
}

pub fn is_color_enabled() -> bool {
    !FORCE_NO_COLOR.load(Ordering::Relaxed)
}

pub fn green(text: &str) -> String {
    if is_color_enabled() {
        format!("\x1b[32m{text}\x1b[0m")
    } else {
        text.to_string()
    }
}

pub fn bold_green(text: &str) -> String {
    if is_color_enabled() {
        format!("\x1b[1;32m{text}\x1b[0m")
    } else {
        text.to_string()
    }
}

pub fn cyan(text: &str) -> String {
    if is_color_enabled() {
        format!("\x1b[36m{text}\x1b[0m")
    } else {
        text.to_string()
    }
}

pub fn bold_cyan(text: &str) -> String {
    if is_color_enabled() {
        format!("\x1b[1;36m{text}\x1b[0m")
    } else {
        text.to_string()
    }
}

pub fn red(text: &str) -> String {
    if is_color_enabled() {
        format!("\x1b[31m{text}\x1b[0m")
    } else {
        text.to_string()
    }
}

pub fn bold(text: &str) -> String {
    if is_color_enabled() {
        format!("\x1b[1m{text}\x1b[0m")
    } else {
        text.to_string()
    }
}
