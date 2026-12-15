use crate::light::*;
use std::{
    ffi::c_void,
    net::UdpSocket,
    time::{Duration, Instant},
};
#[link(name = "kernel32")]
extern "system" {
    fn OpenFileMappingA(access: u32, inherit: i32, name: *const u8) -> *mut c_void;
    fn MapViewOfFile(h: *mut c_void, access: u32, hi: u32, lo: u32, n: usize) -> *const u32;
    fn CloseHandle(h: *mut c_void) -> i32;
    fn UnmapViewOfFile(p: *const u32) -> i32;
}
pub struct Mapping<const N: usize> {
    name: &'static [u8],
    view: *const u32,
    seq: Option<u32>,
    last: Option<Instant>,
}
impl<const N: usize> Mapping<N> {
    pub fn new(name: &'static [u8]) -> Self {
        assert_eq!(name.last(), Some(&0));
        Self {
            name,
            view: std::ptr::null(),
            seq: None,
            last: None,
        }
    }
    pub fn read(&mut self) -> Option<[u32; N]> {
        // The mapped view owns a reference after CloseHandle. Read twice to reject
        // changing frames. The legacy publishers have no atomic commit marker.
        unsafe {
            if self.view.is_null() {
                let h = OpenFileMappingA(4, 0, self.name.as_ptr());
                if h.is_null() {
                    return None;
                }
                self.view = MapViewOfFile(h, 4, 0, 0, N * 4);
                CloseHandle(h);
                if self.view.is_null() {
                    return None;
                }
            }
            let copy = || std::array::from_fn::<_, N, _>(|i| self.view.add(i).read_volatile());
            let data = copy();
            if data != copy() {
                return None;
            }
            if self.seq.replace(data[0])? != data[0] {
                self.last = Some(Instant::now());
            }
            (data[0] != 0 && self.last?.elapsed() < Duration::from_millis(300)).then_some(data)
        }
    }
}
impl<const N: usize> Drop for Mapping<N> {
    fn drop(&mut self) {
        if !self.view.is_null() {
            unsafe {
                UnmapViewOfFile(self.view);
            }
        }
    }
}
pub fn decode(data: [u32; 54]) -> Option<Sh> {
    let sh: Sh =
        std::array::from_fn(|i| std::array::from_fn(|k| f32::from_bits(data[5 + i * 3 + k])));
    sh.iter()
        .flatten()
        .all(|v| v.is_finite() && v.abs() <= 1e12)
        .then_some(sh)
}
pub fn state(d: [u32; 52]) -> Option<Events> {
    let i = |n: usize| d[n + 26] as i32;
    (d[51] != 0).then_some(Events {
        gun: i(7),
        damage: i(8),
        pickup: i(9),
        hp: i(11),
        angle: i(13),
        power: i(14),
        kills: i(15),
        secrets: i(16),
        weapon: i(17),
    })
}
pub struct Demo {
    socket: UdpSocket,
    latest: Option<(Instant, Sh)>,
}
impl Demo {
    pub fn open() -> std::io::Result<Self> {
        Self::bind(39816)
    }
    #[cfg(test)]
    pub fn address(&self) -> std::net::SocketAddr {
        self.socket.local_addr().unwrap()
    }
    pub fn bind(port: u16) -> std::io::Result<Self> {
        let socket = UdpSocket::bind(("127.0.0.1", port))?;
        socket.set_nonblocking(true)?;
        Ok(Self {
            socket,
            latest: None,
        })
    }
    pub fn read(&mut self) -> Option<Sh> {
        let mut buf = [0; 217];
        for _ in 0..64 {
            match self.socket.recv(&mut buf) {
                Ok(216) => {
                    let words = std::array::from_fn(|i| {
                        u32::from_le_bytes(buf[i * 4..i * 4 + 4].try_into().unwrap())
                    });
                    if let Some(sh) = decode(words) {
                        self.latest = Some((Instant::now(), sh))
                    }
                }
                Ok(_) => continue,
                Err(_) => break,
            }
        }
        let (at, sh) = self.latest?;
        (at.elapsed() < Duration::from_millis(300)).then_some(sh)
    }
}
