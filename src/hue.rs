use crate::{light::V, Result};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::{
    fs::{self, File},
    net::Ipv4Addr,
    sync::Arc,
    time::Duration,
};
use tokio::{net::UdpSocket, time::timeout};
use webrtc_dtls::{cipher_suite::CipherSuiteId, config::Config, conn::DTLSConn};
use webrtc_util::Conn;
#[derive(Serialize, Deserialize)]
struct Keys {
    username: String,
    clientkey: String,
    bridge: Ipv4Addr,
}
#[derive(Deserialize)]
struct Channel {
    channel_id: u8,
    position: Position,
}
#[derive(Deserialize)]
struct Position {
    x: f32,
    y: f32,
    z: f32,
}
pub struct Hue {
    http: reqwest::Client,
    keys: Keys,
    pub area: String,
    pub ids: Vec<u8>,
    pub positions: Vec<V>,
}
fn client() -> Result<reqwest::Client> {
    // Hue bridges serve a private certificate. Only contact the configured LAN address.
    Ok(reqwest::Client::builder()
        .no_proxy()
        .redirect(reqwest::redirect::Policy::none())
        .danger_accept_invalid_certs(true)
        .timeout(Duration::from_secs(5))
        .build()?)
}
fn local(ip: Ipv4Addr) -> Result<()> {
    if !ip.is_private() {
        return Err("Use the bridge's private IPv4 address".into());
    }
    Ok(())
}
pub async fn pair(ip: Ipv4Addr) -> Result<()> {
    local(ip)?;
    let http = client()?;
    let keys: Keys = if std::path::Path::new("stream.json").exists() {
        let k: Keys = serde_json::from_slice(&fs::read("stream.json")?)?;
        if k.bridge != ip {
            return Err("Existing stream.json belongs to another bridge".into());
        }
        k
    } else {
        let res: Value = http
            .post(format!("https://{ip}/api"))
            .json(&json!({"devicetype":"room-lights#pc","generateclientkey":true}))
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;
        let s = &res[0]["success"];
        let k = Keys {
            username: s["username"]
                .as_str()
                .ok_or("Press the bridge link button and retry")?
                .into(),
            clientkey: s["clientkey"].as_str().ok_or("Missing client key")?.into(),
            bridge: ip,
        };
        serde_json::to_writer(File::create_new("stream.json")?, &k)?;
        k
    };
    let areas: Value = http
        .get(format!(
            "https://{ip}/clip/v2/resource/entertainment_configuration"
        ))
        .header("hue-application-key", &keys.username)
        .send()
        .await?
        .error_for_status()?
        .json()
        .await?;
    for a in areas["data"].as_array().ok_or("Cannot list areas")? {
        println!(
            "{}  {}  {} channels",
            a["id"],
            a["metadata"]["name"],
            a["channels"].as_array().map_or(0, Vec::len)
        );
    }
    Ok(())
}
impl Hue {
    pub async fn load(area: String) -> Result<Self> {
        if area.len() != 36 || !area.bytes().all(|c| c.is_ascii_hexdigit() || c == b'-') {
            return Err("Set the area UUID in config.json".into());
        }
        let keys: Keys = serde_json::from_slice(&fs::read("stream.json")?)?;
        local(keys.bridge)?;
        let mut h = Self {
            http: client()?,
            keys,
            area,
            ids: vec![],
            positions: vec![],
        };
        let data = h.request(None).await?;
        if data[0]["status"] != "inactive" {
            return Err("Stop the other entertainment stream first".into());
        }
        let mut channels: Vec<Channel> = serde_json::from_value(data[0]["channels"].clone())?;
        channels.sort_by_key(|c| c.channel_id);
        if channels.is_empty() {
            return Err("No Hue channels".into());
        }
        for c in channels {
            let p = c.position;
            h.positions.push([p.x, p.y, p.z]);
            h.ids.push(c.channel_id);
        }
        Ok(h)
    }
    pub async fn request(&self, action: Option<&str>) -> Result<Value> {
        let url = format!(
            "https://{}/clip/v2/resource/entertainment_configuration/{}",
            self.keys.bridge, self.area
        );
        let req = if let Some(a) = action {
            self.http.put(url).json(&json!({"action":a}))
        } else {
            self.http.get(url)
        };
        let reply: Value = req
            .header("hue-application-key", &self.keys.username)
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;
        if !reply["errors"].as_array().is_some_and(Vec::is_empty) {
            return Err("Bridge rejected request".into());
        }
        Ok(reply["data"].clone())
    }
    pub async fn connect(&self) -> Result<DTLSConn> {
        let key = hex::decode(&self.keys.clientkey)?;
        let cfg = Config {
            psk: Some(Arc::new(move |_| Ok(key.clone()))),
            psk_identity_hint: Some(self.keys.username.as_bytes().to_vec()),
            cipher_suites: vec![CipherSuiteId::Tls_Psk_With_Aes_128_Gcm_Sha256],
            ..Default::default()
        };
        let socket = UdpSocket::bind("0.0.0.0:0").await?;
        socket.connect((self.keys.bridge, 2100)).await?;
        Ok(timeout(
            Duration::from_secs(5),
            DTLSConn::new(Arc::new(socket), cfg, true, None),
        )
        .await??)
    }
}
pub async fn send(conn: &DTLSConn, buf: &[u8]) -> Result<()> {
    timeout(Duration::from_millis(250), conn.send(buf)).await??;
    Ok(())
}
pub fn packet(buf: &mut Vec<u8>, area: &str, seq: u8, ids: &[u8], rgb: &[V]) {
    buf.clear();
    buf.extend_from_slice(b"HueStream");
    buf.extend([2, 0, seq, 0, 0, 0, 0]);
    buf.extend(area.as_bytes());
    for (&id, c) in ids.iter().zip(rgb) {
        buf.push(id);
        for x in c {
            buf.extend(((x.clamp(0., 1.) * 65535.) as u16).to_be_bytes());
        }
    }
}
