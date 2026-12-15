use super::*;
#[test]
fn pulse_timing() {
    let mut l = Lamp::new(AXES[4]);
    let mut old = Vec::new();
    let mut new = Vec::new();
    for i in 0..250 {
        let t = i as f32 * 0.004;
        let gaussian = |center: f32, width: f32| (-((t - center) / width).powi(2)).exp();
        let mut sh = [[0.; 3]; 16];
        sh[0][0] = 0.95 * (gaussian(0.12, 0.095) + 0.52 * gaussian(0.36, 0.12));
        old.push(l.step(&sh, 1., 0.004, None)[0]);
        sh[0][0] = 0.95 * (gaussian(0.105, 0.068) + 0.36 * gaussian(0.305, 0.068));
        new.push(l.direct(&sh)[0]);
    }
    let end = |a: &[f32]| a.iter().rposition(|&v| v > 0.35).unwrap() * 4;
    println!(
        "Last sample over 0.35 before timing advance: old {} ms, new {} ms",
        end(&old),
        end(&new)
    );
    assert!(end(&old) > end(&new));
    assert_eq!(l.direct(&[[0.; 3]; 16]), [0.; 3]);
}
#[test]
fn orbit_moves_and_loops() {
    let mut lamp = Lamp::new(AXES[2]);
    let mut colours = Vec::new();
    for step in 0..1400 {
        let c = lamp.step(&orbit(step as f32 * 0.02), 1., 0.02, None);
        assert!(c.iter().all(|v| v.is_finite() && (0.0..=1.0).contains(v)));
        colours.push(c);
    }
    for k in 0..3 {
        let peak = colours.iter().map(|c| c[k]).fold(0., f32::max);
        assert!(peak > 0.3);
    }
    for (a, b) in orbit(0.).iter().flatten().zip(orbit(28.).iter().flatten()) {
        assert!((a - b).abs() < 1e-5);
    }
}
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
    let mut d = input::Demo::bind(0).unwrap();
    let s = std::net::UdpSocket::bind("127.0.0.1:0").unwrap();
    let mut buf = [0; 216];
    buf[20..24].copy_from_slice(&2f32.to_le_bytes());
    s.send_to(&buf, d.address()).unwrap();
    std::thread::sleep(Duration::from_millis(25));
    assert_eq!(d.read().unwrap()[0], [2., 0., 0.]);
    std::thread::sleep(Duration::from_millis(310));
    assert!(d.read().is_none());
}
