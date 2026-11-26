//! SSH sessions over Bluetooth Low Energy: protocol and session code shared
//! by the server and the clients.

pub mod bridge;
pub mod channel;
pub mod link;
pub mod logging;
pub mod name;
pub mod protocol;
pub mod relay;
pub mod resume;
pub mod session;

/// The version every command prints, with the commit it was built from:
/// `0.3.1 (cd16946)`, or `0.3.1~ci45 (c7b971c)` for a package built between
/// releases (build.rs).
pub const VERSION: &str = env!("BLESSH_BUILD");
