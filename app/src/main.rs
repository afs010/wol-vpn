use dioxus::prelude::*;
use russh::client;
use russh::keys::PublicKeyOrCertificate;
use russh::{ChannelMsg, Disconnect};
use std::sync::Arc;
use std::time::Duration;

const CSS: &str = "
:root{color-scheme:light dark}
body{margin:0;font-family:system-ui;background:Canvas;color:CanvasText}
main{padding:48px 24px;display:flex;flex-direction:column;gap:14px}
label{display:flex;flex-direction:column;gap:4px}
input{font-size:16px;padding:12px;border:1px solid GrayText;border-radius:6px}
button{align-self:center;width:180px;height:180px;border-radius:50%;margin-top:20px;
 border:10px solid #1f8a70;background:transparent;color:inherit;font-size:22px}
button:disabled{opacity:.5}
p{text-align:center}
";

fn main() { dioxus::launch(App); }

struct Cliente;

impl client::Handler for Cliente {
    type Error = russh::Error;

    // Acepta cualquier clave del servidor (la conexión va por la VPN).
    async fn check_server_key(
        &mut self,
        _clave: &PublicKeyOrCertificate,
    ) -> Result<bool, Self::Error> {
        Ok(true)
    }
}

async fn despertar(
    host: String,
    puerto: u16,
    usuario: String,
    password: String,
    mac: String,
) -> Result<String, String> {
    let host = host.trim().to_string();
    let usuario = usuario.trim().to_string();
    let mac = mac.trim().to_string();
    if host.is_empty() || usuario.is_empty() || mac.is_empty() {
        return Err("Rellena servidor, usuario y MAC".into());
    }

    let config = Arc::new(client::Config::default());
    let mut sesion = tokio::time::timeout(
        Duration::from_secs(10),
        client::connect(config, (host.as_str(), puerto), Cliente),
    )
    .await
    .map_err(|_| "Tiempo de espera agotado al conectar por SSH".to_string())?
    .map_err(|e| format!("No llego al servidor SSH. ¿Está la VPN conectada? ({e})"))?;

    let auth = sesion.authenticate_password(usuario, password).await
        .map_err(|e| format!("Error de autenticación SSH: {e}"))?;
    if !auth.success() {
        return Err("Usuario o contraseña SSH incorrectos".into());
    }

    let mut canal = sesion.channel_open_session().await
        .map_err(|e| format!("No se pudo abrir la sesión SSH: {e}"))?;
    let comando = format!("wakeonlan {mac}");
    canal.exec(true, comando).await
        .map_err(|e| format!("No se pudo enviar la orden SSH: {e}"))?;

    let mut salida = Vec::new();
    let mut codigo = None;
    while let Some(msg) = canal.wait().await {
        match msg {
            ChannelMsg::Data { data } => salida.extend_from_slice(&data),
            ChannelMsg::ExtendedData { data, .. } => salida.extend_from_slice(&data),
            ChannelMsg::ExitStatus { exit_status } => codigo = Some(exit_status),
            _ => {}
        }
    }
    let _ = sesion.disconnect(Disconnect::ByApplication, "", "es").await;

    let texto = String::from_utf8_lossy(&salida).trim().to_string();
    if codigo.unwrap_or(1) == 0 {
        Ok(if texto.is_empty() { "Paquete enviado".into() } else { texto })
    } else {
        Err(if texto.is_empty() { "El servidor devolvió un error".into() } else { texto })
    }
}

#[component]
fn App() -> Element {
    let mut host = use_signal(|| "10.8.0.1".to_string());
    let mut puerto = use_signal(|| "22".to_string());
    let mut usuario = use_signal(|| "wol".to_string());
    let mut password = use_signal(String::new);
    let mut mac = use_signal(String::new);
    let mut estado = use_signal(String::new);
    let mut ocupado = use_signal(|| false);

    // Recupera los ajustes guardados: [host, puerto, usuario, password, mac]
    use_future(move || async move {
        let mut js = document::eval("dioxus.send(JSON.parse(localStorage.getItem('wol')))");
        if let Ok(Some(v)) = js.recv::<Option<Vec<String>>>().await {
            if v.len() >= 5 {
                host.set(v[0].clone());
                puerto.set(v[1].clone());
                usuario.set(v[2].clone());
                password.set(v[3].clone());
                mac.set(v[4].clone());
            }
        }
    });

    let pulsar = move |_| async move {
        let Ok(p) = puerto().trim().parse::<u16>() else {
            estado.set("Puerto SSH no válido".into());
            return;
        };
        ocupado.set(true);
        estado.set("Enviando orden por SSH…".into());
        let datos = serde_json::json!([host(), puerto(), usuario(), password(), mac()]).to_string();
        let _ = document::eval(&format!("localStorage.setItem('wol', JSON.stringify({datos}))"));
        let r = despertar(host(), p, usuario(), password(), mac()).await;
        estado.set(r.unwrap_or_else(|e| e));
        ocupado.set(false);
    };

    rsx! {
        style { {CSS} }
        main {
            h1 { "Despertar mi PC" }
            label { "Servidor SSH (IP dentro de la VPN)"
                input { value: "{host}", placeholder: "10.8.0.1", oninput: move |e| host.set(e.value()) } }
            label { "Puerto SSH"
                input { value: "{puerto}", r#type: "number", oninput: move |e| puerto.set(e.value()) } }
            label { "Usuario SSH"
                input { value: "{usuario}", oninput: move |e| usuario.set(e.value()) } }
            label { "Contraseña SSH"
                input { r#type: "password", value: "{password}", oninput: move |e| password.set(e.value()) } }
            label { "MAC del PC"
                input { value: "{mac}", placeholder: "AA:BB:CC:DD:EE:FF", oninput: move |e| mac.set(e.value()) } }
            button { disabled: ocupado(), onclick: pulsar, "Encender" }
            p { role: "status", "{estado}" }
        }
    }
}
