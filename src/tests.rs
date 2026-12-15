use super::*;
#[test]
fn directional_sweep() {
    for (i, p) in AXES.into_iter().enumerate() {
        let sh = basis(p).map(|v| [v, 0., 0.]);
        let levels = AXES.map(|d| Lamp::new(d).step(&sh, 1., 0.016, None)[0]);
        for (j, x) in levels.iter().enumerate() {
            if i != j {
                assert!(levels[i] > *x)
            }
        }
    }
}
#[test]
fn dark_is_valid() {
    let mut data = [0; 54];
    data[5] = f32::NAN.to_bits();
    assert!(input::decode(data).is_none());
    let mut l = Lamp::new(AXES[4]);
    assert!(l.step(&basis(AXES[4]).map(|x| [x; 3]), 1., 0.01, None)[0] > 0.5);
    assert_eq!(
        l.step(&input::decode([0; 54]).unwrap(), 1., 0.01, None),
        [0.; 3]
    );
}
#[test]
fn events() {
    let mut d = [0; 52];
    assert!(input::state(d).is_none());
    d[51] = 1;
    d[37] = 100;
    let mut l = Lamp::new(AXES[0]);
    let sh = [[0.; 3]; 16];
    l.step(&sh, 1., 0.01, input::state(d));
    d[35] = 1;
    assert!(l.step(&sh, 1., 0.01, input::state(d))[0] > 0.7);
}
#[test]
fn encoding() {
    let mut b = vec![];
    hue::packet(&mut b, &"a".repeat(36), 255, &[7], &[[1.1, 0.5, -1.]]);
    assert_eq!(b[11], 255);
    assert_eq!(&b[52..], &[7, 255, 255, 127, 255, 0, 0]);
}
#[test]
fn demo_wire() {
    let mut d = input::Demo::open().unwrap();
    let s = std::net::UdpSocket::bind("127.0.0.1:0").unwrap();
    let mut buf = [0; 216];
    buf[20..24].copy_from_slice(&2f32.to_le_bytes());
    s.send_to(&buf, "127.0.0.1:39816").unwrap();
    std::thread::sleep(Duration::from_millis(25));
    assert_eq!(d.read().unwrap()[0], [2., 0., 0.]);
    std::thread::sleep(Duration::from_millis(310));
    assert!(d.read().is_none());
}
