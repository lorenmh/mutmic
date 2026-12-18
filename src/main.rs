use rune_shell::shortcuts::{Backend, Shortcut, ShortcutId, ShortcutPhase, macos::Native};
use std::{
    cell::{Cell, RefCell},
    ffi::{CStr, c_char},
    sync::Arc,
};

unsafe extern "C" {
    fn run_app();
    fn input_status() -> i32;
    fn toggle_input();
}

struct Keys {
    backend: Native,
    current: Option<(ShortcutId, Shortcut)>,
}
thread_local! {
    static KEYS: RefCell<Option<Keys>> = const {RefCell::new(None)};
    static DOWN: Cell<bool> = const {Cell::new(false)};
}

fn parse(value: &str) -> Option<Shortcut> {
    let key: Shortcut = value.parse().ok()?;
    (key.mods != 0).then_some(key)
}

fn register(value: &str) -> Result<(), String> {
    let shortcut = parse(value).ok_or("Include a modifier and a key, such as cmd+shift+a.")?;
    KEYS.with_borrow_mut(|slot| {
        if slot.is_none() {
            let backend = Native::new(Arc::new(|_, phase, _| {
                let pressed = phase == ShortcutPhase::Pressed;
                if !DOWN.replace(pressed) && pressed {
                    // Carbon delivers the event on the application thread.
                    unsafe { toggle_input() }
                }
            }))
            .map_err(|e| e.to_string())?;
            *slot = Some(Keys {
                backend,
                current: None,
            });
        }
        let keys = slot.as_mut().unwrap();
        if keys
            .current
            .as_ref()
            .is_some_and(|(_, old)| old == &shortcut)
        {
            return Ok(());
        }
        // Keep the working binding until macOS accepts the replacement.
        let id = ShortcutId(keys.current.as_ref().map_or(1, |(id, _)| 3 - id.0));
        keys.backend
            .register(id, &shortcut)
            .map_err(|e| e.to_string())?;
        if let Some((old, _)) = &keys.current {
            if let Err(e) = keys.backend.unregister(*old) {
                let _ = keys.backend.unregister(id);
                return Err(e.to_string());
            }
        }
        keys.current = Some((id, shortcut));
        DOWN.set(false);
        Ok(())
    })
}

#[unsafe(no_mangle)]
unsafe extern "C" fn bind_key(value: *const c_char) -> bool {
    // NSString's UTF8String remains valid for this synchronous call.
    match register(&unsafe { CStr::from_ptr(value) }.to_string_lossy()) {
        Ok(()) => true,
        Err(err) => {
            eprintln!("Mutmic: {err}");
            false
        }
    }
}

fn main() {
    if std::env::args().nth(1).as_deref() == Some("--status") {
        let status = match unsafe { input_status() } {
            0 => "Unmuted",
            1 => "Muted",
            -1 => "Mute unavailable",
            _ => "No default input",
        };
        println!("{status}");
        return;
    }
    unsafe { run_app() }
}

#[test]
fn shortcut_validation() {
    assert!(parse("a").is_none());
    assert!(parse("cmd+shift").is_none());
    assert!(parse("cmd+shift+a").is_some());
    assert_eq!(parse("control+option+m"), parse("ctrl+alt+m"));
}
