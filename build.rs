use std::{env, process::Command};
fn main() {
    let obj = format!("{}/app.o", env::var("OUT_DIR").unwrap());
    assert!(
        Command::new("clang")
            .args(["-fobjc-arc", "-fblocks", "-c", "src/app.m", "-o", &obj])
            .status()
            .unwrap()
            .success()
    );
    println!("cargo:rerun-if-changed=src/app.m");
    println!("cargo:rustc-link-arg={obj}");
    for framework in ["AppKit", "CoreAudio", "Foundation"] {
        println!("cargo:rustc-link-lib=framework={framework}");
    }
}
