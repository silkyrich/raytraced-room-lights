mod hue;
mod input;
mod light;
use light::*;
use std::{
    sync::atomic::{AtomicBool, Ordering},
    time::{Duration, Instant},
};
type Result<T> = std::result::Result<T, Box<dyn std::error::Error + Send + Sync>>;
static RUN: AtomicBool = AtomicBool::new(true);
#[link(name = "winmm")]
extern "system" {
    fn timeBeginPeriod(period: u32) -> u32;
    fn timeEndPeriod(period: u32) -> u32;
}

// Keep a 1 ms timer request only for the lifetime of a live DTLS stream.
// Otherwise Windows can quantize a 20 ms deadline into alternating 16/32 ms waits.
struct StreamTimer;
impl StreamTimer {
    fn request() -> Option<Self> {
        (unsafe { timeBeginPeriod(1) } == 0).then(|| Self)
    }
}
impl Drop for StreamTimer {
    fn drop(&mut self) {
        unsafe {
            timeEndPeriod(1);
        }
    }
}
#[derive(serde::Deserialize, Default)]
struct Settings {
    area: String,
    brightness: f32,
    #[serde(default)]
    positions: Vec<Option<V>>,
    #[serde(default)]
    gains: Vec<f32>,
}
fn bench() {
    let mut lamps: Vec<_> = AXES.iter().cycle().take(9).map(|&v| Lamp::new(v)).collect();
    let mut sh = [[0.; 3]; 16];
    let now = Instant::now();
    for i in 0..100_000 {
        sh[0] = [(i % 100) as f32 / 100., 0.5, 0.2];
        for l in &mut lamps {
            std::hint::black_box(l.step(
                &sh,
                1.,
                0.008,
                Some(Events {
                    hp: 100,
                    ..Default::default()
                }),
            ));
        }
    }
    println!(
        "9 lamps, 100000 updates, {:.3} us/update (projection and effects only)",
        now.elapsed().as_secs_f64() * 10.
    );
}
#[tokio::main(worker_threads = 2)]
async fn main() -> Result<()> {
    let args: Vec<_> = std::env::args().skip(1).collect();
    let mode = args.first().map(String::as_str).unwrap_or("");
    let scale = match mode {
        "pair" if args.len() == 2 => return hue::pair(args[1].parse()?).await,
        "bench" => {
            bench();
            return Ok(());
        }
        "demo" | "doom" | "orbit" | "quake" => 1.,
        "hl1" => 0.1,
        "remix" => 12.,
        _ => {
            println!(
                "room-lights pair BRIDGE_IP | bench | demo/doom/hl1/quake/remix/orbit [--live]"
            );
            return Ok(());
        }
    };
    let live = args.len() == 2 && args[1] == "--live";
    if args.len() > 1 && !live {
        return Err("Unknown option".into());
    }
    ctrlc::set_handler(|| RUN.store(false, Ordering::Relaxed))?;
    // A tray-owned reader shuts down when its parent closes the pipe, even
    // while waiting for a game. Ordinary console launches still use Ctrl+C.
    let tray = std::env::var("ROOM_LIGHTS_TRAY").as_deref() == Ok("1");
    if tray {
        std::thread::spawn(|| {
            let mut line = String::new();
            let _ = std::io::stdin().read_line(&mut line);
            RUN.store(false, Ordering::Relaxed);
        });
    }
    let cfg: Settings = if live {
        serde_json::from_slice(&std::fs::read("config.json")?)?
    } else {
        Settings {
            brightness: 1.,
            ..Default::default()
        }
    };
    let mut demo = if mode == "demo" {
        Some(input::Demo::open()?)
    } else {
        None
    };
    let mut mapping = input::Mapping::<54>::new(if mode == "quake" {
        b"GameLightsQuakeProbe3\0"
    } else {
        b"GameLightsRtProbe3\0"
    });
    let mut engine = input::Mapping::<52>::new(b"GameLightsDoomProbe2\0");
    let start = Instant::now();
    let mut read = || match &mut demo {
        _ if mode == "orbit" => Some(orbit(start.elapsed().as_secs_f32())),
        Some(d) => d.read(),
        None => mapping.read().and_then(input::decode),
    };
    println!("Waiting for {mode}. Ctrl+C exits.");
    while read().is_none() {
        if !RUN.load(Ordering::Relaxed) {
            return Ok(());
        }
        tokio::time::sleep(Duration::from_millis(20)).await;
    }
    let bridge = if live {
        Some(hue::Hue::load(cfg.area.clone()).await?)
    } else {
        None
    };
    let positions = bridge.as_ref().map_or(&AXES[..], |b| &b.positions[..]);
    let mut lamps: Vec<_> = positions
        .iter()
        .enumerate()
        .map(|(i, &p)| Lamp::new(cfg.positions.get(i).copied().flatten().unwrap_or(p)))
        .collect();
    let mut rgb = vec![[0.; 3]; lamps.len()];
    if let Some(b) = &bridge {
        println!("Channel IDs {:?}, positions {:?}", b.ids, b.positions);
        if !RUN.load(Ordering::Relaxed) || read().is_none() {
            return Ok(());
        }
        b.request(Some("start")).await?;
    } else {
        println!("Preview RGB • left / right / front / back / up / down")
    }
    let result: Result<()> = async {
        let socket = if let Some(b) = &bridge {
            Some(b.connect().await?)
        } else {
            None
        };
        let _timer = socket.as_ref().and_then(|_| StreamTimer::request());
        let mut last = Instant::now();
        if live {
            eprintln!("Streaming {mode}");
        }
        let mut fresh = last;
        let mut send = last;
        let mut report = last;
        let mut seq = 0u8;
        let mut buf = Vec::with_capacity(256);
        let mut previous = [[0.; 3]; 16];
        while RUN.load(Ordering::Relaxed) {
            let now = Instant::now();
            let dt = (now - last).as_secs_f32().min(0.1);
            last = now;
            let sh = if let Some(s) = read() {
                fresh = now;
                previous = s;
                s
            } else if now - fresh < Duration::from_millis(20) {
                previous
            } else if now - fresh > Duration::from_secs(2) {
                break;
            } else {
                [[0.; 3]; 16]
            };
            let events = if matches!(mode, "doom" | "hl1") {
                engine.read().and_then(input::state)
            } else {
                None
            };
            for (i, lamp) in lamps.iter_mut().enumerate() {
                let gain = cfg.brightness.clamp(0., 1.)
                    * cfg.gains.get(i).copied().unwrap_or(1.).clamp(0., 1.);
                let colour = if matches!(mode, "demo" | "orbit") {
                    lamp.direct(&sh)
                } else {
                    lamp.step(&sh, scale, dt, events)
                };
                rgb[i] = colour.map(|v| v * gain);
            }
            if now >= send {
                if let (Some(b), Some(s)) = (&bridge, &socket) {
                    hue::packet(&mut buf, &b.area, seq, &b.ids, &rgb);
                    hue::send(s, &buf).await?;
                    seq = seq.wrapping_add(1);
                }
                let interval = Duration::from_millis(20);
                send += interval;
                if send <= now {
                    send = now + interval;
                }
            }
            if !tray && now >= report {
                println!("{rgb:.2?}");
                report = now + Duration::from_millis(500);
            }
            if live {
                // Sample synthetic inputs at the output deadline. Keep faster
                // game polling for the temporal filter and short engine events.
                let wake = if matches!(mode, "demo" | "orbit") {
                    send
                } else {
                    send.min(now + Duration::from_millis(4))
                };
                tokio::time::sleep_until(wake.into()).await;
            } else {
                tokio::time::sleep(Duration::from_millis(8)).await;
            }
        }
        Ok(())
    }
    .await;
    if let Some(b) = bridge {
        b.request(Some("stop")).await?;
    }
    result
}
#[cfg(test)]
mod tests;
