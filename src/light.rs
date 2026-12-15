pub type V = [f32; 3];
pub type Sh = [V; 16];

// Three broad sources in the same level frame as the game probes.
// A slow vertical wave brings each colour over the ceiling in turn.
pub fn orbit(seconds: f32) -> Sh {
    let mut out = [[0.; 3]; 16];
    let phase = seconds * std::f32::consts::TAU / 14.;
    for (i, rgb) in [[1., 0.025, 0.13], [0.01, 0.66, 1.], [1., 0.52, 0.015]]
        .into_iter()
        .enumerate()
    {
        let offset = i as f32 * std::f32::consts::TAU / 3.;
        let angle = phase + offset + 0.32 * (phase * 0.5 + offset).sin();
        let elevation = 0.28 + 0.73 * (phase + offset).sin();
        let dir = [
            angle.sin() * elevation.cos(),
            angle.cos() * elevation.cos(),
            elevation.sin(),
        ];
        for (j, w) in basis(dir).iter().enumerate() {
            let spread = match j {
                0 => 1.,
                1..=3 => 0.86,
                4..=8 => 0.57,
                _ => 0.28,
            };
            for k in 0..3 {
                out[j][k] += 0.52 * w * spread * rgb[k];
            }
        }
    }
    out
}
pub const AXES: [V; 6] = [
    [-1., 0., 0.],
    [1., 0., 0.],
    [0., 1., 0.],
    [0., -1., 0.],
    [0., 0., 1.],
    [0., 0., -1.],
];
pub fn dot(a: V, b: V) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}
pub fn unit(v: V) -> V {
    let n = dot(v, v).sqrt().max(1e-6);
    v.map(|x| x / n)
}
pub fn basis([x, y, z]: V) -> [f32; 16] {
    [
        0.282095,
        0.488603 * y,
        0.488603 * z,
        0.488603 * x,
        1.092548 * x * y,
        1.092548 * y * z,
        0.315392 * (3. * z * z - 1.),
        1.092548 * x * z,
        0.546274 * (x * x - y * y),
        0.590044 * y * (3. * x * x - y * y),
        2.890611 * x * y * z,
        0.457046 * y * (5. * z * z - 1.),
        0.373176 * z * (5. * z * z - 3.),
        0.457046 * x * (5. * z * z - 1.),
        1.445306 * z * (x * x - y * y),
        0.590044 * x * (x * x - 3. * y * y),
    ]
}
fn peak(v: V) -> f32 {
    v.into_iter().fold(0., f32::max)
}
fn blend(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}
#[derive(Default, Clone, Copy)]
pub struct Events {
    pub gun: i32,
    pub damage: i32,
    pub pickup: i32,
    pub hp: i32,
    pub angle: i32,
    pub power: i32,
    pub kills: i32,
    pub secrets: i32,
    pub weapon: i32,
}
pub struct Lamp {
    weights: [f32; 16],
    side: f32,
    forward: f32,
    level: f32,
    quick: f32,
    colour: V,
    flash: V,
    previous: Option<Events>,
}
impl Lamp {
    pub fn new(p: V) -> Self {
        let dir = unit(p);
        let mut weights = basis(dir);
        for (i, w) in weights.iter_mut().enumerate() {
            *w *= match i {
                0 => 1.,
                1..=3 => 0.85,
                4..=8 => 0.55,
                _ => 0.25,
            };
        }
        Self {
            weights,
            side: dir[0],
            forward: dir[1],
            level: 0.,
            quick: 0.,
            colour: [0.; 3],
            flash: [0.; 3],
            previous: None,
        }
    }
    fn project(&self, sh: &Sh, gain: f32) -> V {
        let mut rgb = [0.; 3];
        for (w, row) in self.weights.iter().zip(sh) {
            for k in 0..3 {
                rgb[k] += w * row[k] * gain;
            }
        }
        rgb
    }
    // Analytic inputs have no Monte Carlo noise. Skip temporal filtering.
    pub fn direct(&self, sh: &Sh) -> V {
        let rgb = self.project(sh, 1.);
        let top = peak(rgb);
        let lit = (top / (top + 0.1)).powf(0.9);
        rgb.map(|v| lit * (v / top.max(1e-6)).clamp(0., 1.).powf(1.6))
    }
    pub fn step(&mut self, sh: &Sh, gain: f32, dt: f32, events: Option<Events>) -> V {
        let rgb = self.project(sh, gain);
        let top = peak(rgb);
        let ease = |rate: f32| 1. - (-dt * rate).exp();
        let reference = self.level.max(1.5 * peak(sh[0]) * 0.282095 * gain) + 0.025;
        self.quick = blend(self.quick, top, ease(30.));
        let real = (((self.quick - self.level).abs() / reference - 0.15) / 0.3)
            .clamp(0., 1.)
            .powf(1.5);
        let snap = (top - self.level).abs() > 0.6 * reference || top == 0.;
        if snap {
            self.quick = top;
            self.level = top;
        } else {
            self.level = blend(self.level, self.quick, ease(12. + 48. * real));
        }
        let lit = (self.level / (self.level + 0.1)).powf(0.9);
        // A saturated colour swap can leave the peak unchanged. Respond to
        // large chromatic changes too, without amplifying dark probe noise.
        let hue = rgb.map(|v| (v / top.max(1e-6)).clamp(0., 1.));
        let shift = peak(std::array::from_fn(|k| (hue[k] - self.colour[k]).abs()));
        let chroma = ((shift - 0.18) / 0.42).clamp(0., 1.) * (top / 0.04).min(1.);
        let response = if snap {
            1.
        } else {
            ease(4. + 56. * real.max(chroma))
        };
        let mut out = [0.; 3];
        for k in 0..3 {
            self.colour[k] = blend(self.colour[k], hue[k], response);
            out[k] = lit * self.colour[k].powf(1.6);
            self.flash[k] *= (-dt * 12.).exp();
        }
        if let Some(e) = events {
            let prev = self.previous.unwrap_or(e);
            if e.pickup > prev.pickup || e.secrets > prev.secrets {
                self.flash = [0.8, 0.6, 0.1]
            } else if e.gun > prev.gun {
                self.flash = match e.weapon {
                    5 => [1., 0.45, 0.1],
                    6 => [0.1, 0.35, 1.],
                    7 => [0.3, 1., 0.25],
                    _ => [0.75, 0.55, 0.3],
                }
                .map(|v| v * (0.6 + 0.4 * self.forward))
            } else if e.kills > prev.kills {
                self.flash = [0.5, 0.18, 0.05]
            }
            let side = if (-135..=135).contains(&e.angle) {
                1. - 0.45 * (self.side + (e.angle as f32).to_radians().sin()).abs()
            } else {
                1.
            };
            let hurt = (e.damage.max(0) as f32 / 100.).sqrt().min(1.) * side.max(0.4);
            for (bit, tint, amount, floor) in [
                (1, [1., 0.12, 0.08], 0.45, 0.),
                (2, [0.3, 1., 0.25], 0.55, 0.12),
                (4, [0.92, 0.96, 1.], 0.9, 0.75),
                (8, [0.45, 1., 0.45], 0.6, 0.5),
                (16, [0.55, 0.6, 0.7], 0.6, 0.),
            ] {
                if e.power & bit != 0 {
                    for k in 0..3 {
                        out[k] = blend(out[k], tint[k] * lit.max(floor), amount);
                    }
                }
            }
            for k in 0..3 {
                out[k] = blend(out[k].max(self.flash[k]), [1., 0.93, 0.88][k], hurt);
            }
            if e.hp <= 0 {
                out = [0.18, 0., 0.]
            }
        }
        self.previous = events;
        out
    }
}
