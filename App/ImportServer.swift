import Foundation
import Network

/// A tiny HTTP server on the local network. It serves an upload page and accepts
/// configuration files posted from a phone or computer browser.
///
/// GET  /        → upload page
/// POST /upload  → raw file body, file name in the `X-File-Name` header (percent-encoded)
final class ImportServer: @unchecked Sendable {
    /// Called on the main queue for each received file. Return nil on success or an error message.
    var onFile: ((_ name: String, _ text: String) async -> String?)?

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "TVGuard.ImportServer")
    private static let maxBody = 256 * 1024

    private(set) var port: UInt16 = 0

    func start(preferredPort: UInt16 = 8080) throws {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        let listener: NWListener
        if let port = NWEndpoint.Port(rawValue: preferredPort), let l = try? NWListener(using: params, on: port) {
            listener = l
        } else {
            listener = try NWListener(using: params)
        }
        listener.newConnectionHandler = { [weak self] conn in self?.handle(conn) }
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready, .failed, .cancelled: ready.signal()
            default: break
            }
        }
        listener.start(queue: queue)
        _ = ready.wait(timeout: .now() + 3)
        port = listener.port?.rawValue ?? preferredPort
        self.listener = listener
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    // MARK: - HTTP

    private func handle(_ conn: NWConnection) {
        conn.start(queue: queue)
        receive(conn, buffer: Data())
    }

    private func receive(_ conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            guard let self else { return conn.cancel() }
            var buffer = buffer
            if let data { buffer.append(data) }

            if let request = HTTPRequest(buffer) {
                if request.body.count >= request.contentLength {
                    self.respond(to: request, on: conn)
                    return
                }
                if request.contentLength > Self.maxBody {
                    self.send(conn, status: "413 Payload Too Large", body: String(localized: "File too large"))
                    return
                }
            }
            if isComplete || error != nil || buffer.count > Self.maxBody + 16 * 1024 {
                conn.cancel()
                return
            }
            self.receive(conn, buffer: buffer)
        }
    }

    private func respond(to request: HTTPRequest, on conn: NWConnection) {
        switch (request.method, request.path) {
        case ("GET", "/"), ("GET", "/index.html"):
            send(conn, status: "200 OK", contentType: "text/html; charset=utf-8", body: Self.page)

        case ("POST", "/upload"):
            let rawName = request.headers["x-file-name"] ?? "VPN.conf"
            let name = rawName.removingPercentEncoding ?? rawName
            guard let text = String(data: request.body.prefix(request.contentLength), encoding: .utf8) else {
                send(conn, status: "400 Bad Request", body: String(localized: "The file is not text."))
                return
            }
            Task { @MainActor in
                let failure = await self.onFile?(name, text)
                self.queue.async {
                    if let failure {
                        self.send(conn, status: "422 Unprocessable Entity", body: failure)
                    } else {
                        self.send(conn, status: "200 OK", body: String(localized: "Added to your Apple TV."))
                    }
                }
            }

        default:
            send(conn, status: "404 Not Found", body: "Not found")
        }
    }

    private func send(_ conn: NWConnection, status: String, contentType: String = "text/plain; charset=utf-8", body: String) {
        let bodyData = Data(body.utf8)
        var head = "HTTP/1.1 \(status)\r\n"
        head += "Content-Type: \(contentType)\r\n"
        head += "Content-Length: \(bodyData.count)\r\n"
        head += "Connection: close\r\n\r\n"
        conn.send(content: Data(head.utf8) + bodyData, completion: .contentProcessed { _ in conn.cancel() })
    }

    // MARK: - Page

    private static let page = """
    <!doctype html>
    <html lang="en"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
    <meta name="color-scheme" content="light dark">
    <title>TVGuard</title>
    <style>
      :root{--bg:#f2f2f7;--card:#fff;--text:#1c1c1e;--muted:#6e6e73;--line:#d8d8de;--accent:#0a84ff;--ok:#1f9d55;--err:#d93025;--field:#f7f7fa}
      @media (prefers-color-scheme:dark){:root{--bg:#000;--card:#1c1c1e;--text:#f2f2f7;--muted:#98989f;--line:#38383a;--field:#2c2c2e;--ok:#32d74b;--err:#ff6961}}
      *{box-sizing:border-box}
      body{margin:0;min-height:100vh;background:var(--bg);color:var(--text);font:16px/1.45 -apple-system,BlinkMacSystemFont,system-ui,sans-serif;-webkit-font-smoothing:antialiased;padding:max(24px,env(safe-area-inset-top)) 16px 40px}
      main{max-width:480px;margin:0 auto}
      header{text-align:center;margin:8px 0 24px}
      .logo{width:64px;height:64px;margin:0 auto 14px;border-radius:16px;display:grid;place-items:center;background:linear-gradient(145deg,#2c8cff,#0050d0);box-shadow:0 8px 24px rgba(10,132,255,.35)}
      .logo svg{width:34px;height:34px}
      h1{font-size:24px;margin:0 0 6px;letter-spacing:-.02em}
      header p{margin:0;color:var(--muted)}
      .card{background:var(--card);border-radius:18px;padding:20px;box-shadow:0 1px 3px rgba(0,0,0,.06)}
      .drop{position:relative;display:flex;flex-direction:column;align-items:center;gap:6px;padding:28px 16px;border:2px dashed var(--line);border-radius:14px;text-align:center;cursor:pointer;transition:border-color .2s,background .2s}
      .drop:hover,.drop.over{border-color:var(--accent);background:rgba(10,132,255,.06)}
      .drop input{position:absolute;inset:0;opacity:0;cursor:pointer}
      .drop strong{font-size:17px}
      .drop span{color:var(--muted);font-size:14px}
      .drop svg{width:30px;height:30px;color:var(--accent)}
      #files{list-style:none;margin:12px 0 0;padding:0;display:flex;flex-wrap:wrap;gap:8px}
      #files li{background:var(--field);border:1px solid var(--line);border-radius:999px;padding:4px 12px;font-size:14px}
      details{margin-top:18px;border-top:1px solid var(--line);padding-top:14px}
      summary{cursor:pointer;color:var(--accent);font-weight:600;list-style:none}
      summary::-webkit-details-marker{display:none}
      summary::before{content:"+ "} details[open] summary::before{content:"- "}
      label{display:block;font-size:13px;font-weight:600;color:var(--muted);text-transform:uppercase;letter-spacing:.04em;margin:14px 0 6px}
      input[type=text],textarea{width:100%;background:var(--field);color:var(--text);border:1px solid var(--line);border-radius:12px;padding:12px;font-size:16px;outline:none;transition:border-color .2s,box-shadow .2s}
      input[type=text]:focus,textarea:focus{border-color:var(--accent);box-shadow:0 0 0 4px rgba(10,132,255,.18)}
      textarea{height:170px;resize:vertical;font:14px/1.4 ui-monospace,SFMono-Regular,Menlo,monospace}
      button{width:100%;margin-top:20px;padding:15px;font-size:17px;font-weight:600;border:0;border-radius:14px;background:var(--accent);color:#fff;cursor:pointer;transition:transform .1s,opacity .2s}
      button:active{transform:scale(.98)}
      button:disabled{opacity:.5;cursor:default}
      #out{list-style:none;margin:16px 0 0;padding:0;display:grid;gap:8px}
      #out li{display:flex;gap:10px;align-items:flex-start;padding:12px 14px;border-radius:12px;font-size:15px;background:var(--field)}
      #out li.ok{color:var(--ok)} #out li.err{color:var(--err)}
      #out li b{flex:none}
      footer{text-align:center;color:var(--muted);font-size:13px;margin-top:20px}
    </style></head><body><main>
    <header>
      <div class="logo"><svg viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5z"/><rect x="9" y="11" width="6" height="5" rx="1"/><path d="M10 11V9a2 2 0 0 1 4 0v2"/></svg></div>
      <h1>TVGuard</h1>
      <p data-i18n="sub">Send a VPN profile to your Apple TV</p>
    </header>
    <div class="card">
      <div class="drop" id="drop">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 16V4m0 0-4 4m4-4 4 4"/><path d="M4 16v3a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-3"/></svg>
        <strong data-i18n="choose">Choose .conf files</strong>
        <span data-i18n="drop">or drop them here</span>
        <input id="f" type="file" multiple accept=".conf,.ovpn,text/plain">
      </div>
      <ul id="files"></ul>
      <details>
        <summary data-i18n="paste">Paste a configuration instead</summary>
        <label for="n" data-i18n="name">Profile name</label><input id="n" type="text" autocomplete="off">
        <label for="t" data-i18n="config">Configuration</label><textarea id="t" spellcheck="false" autocapitalize="off" placeholder="[Interface]&#10;PrivateKey = ...&#10;Address = ...&#10;&#10;[Peer]&#10;PublicKey = ...&#10;Endpoint = ..."></textarea>
      </details>
      <button id="go" data-i18n="send">Send to Apple TV</button>
      <ul id="out"></ul>
    </div>
    <footer data-i18n="keep">Keep the import screen open on your TV while sending.</footer>
    </main>
    <script>
    const FR={sub:'Envoyez un profil VPN sur votre Apple TV',choose:'Choisir des fichiers .conf',drop:'ou déposez-les ici',paste:'Coller une configuration',name:'Nom du profil',config:'Configuration',send:'Envoyer sur l’Apple TV',keep:'Laissez l’écran d’import ouvert sur la TV pendant l’envoi.',sending:'Envoi...',nothing:'Rien à envoyer',nothingMsg:'choisissez un fichier ou collez une configuration',unreachable:'Apple TV injoignable',myvpn:'Mon VPN'};
    const EN={sending:'Sending...',nothing:'Nothing to send',nothingMsg:'choose a file or paste a configuration',unreachable:'Apple TV unreachable',myvpn:'My VPN'};
    const L=(navigator.language||'').toLowerCase().startsWith('fr')?FR:{};
    const tr=k=>L[k]||EN[k]||document.querySelector('[data-i18n="'+k+'"]').textContent;
    if(L===FR){document.documentElement.lang='fr';document.querySelectorAll('[data-i18n]').forEach(e=>{const k=e.dataset.i18n;if(FR[k])e.textContent=FR[k]})}
    const $=id=>document.getElementById(id);
    const out=$('out'),input=$('f'),drop=$('drop'),go=$('go');
    function line(ok,name,msg){const li=document.createElement('li');li.className=ok?'ok':'err';const b=document.createElement('b');b.textContent=ok?'OK':'!';const s=document.createElement('span');s.textContent=name+' - '+msg;li.append(b,s);out.appendChild(li)}
    function showFiles(){const ul=$('files');ul.textContent='';for(const f of input.files){const li=document.createElement('li');li.textContent=f.name;ul.appendChild(li)}}
    $('n').value=tr('myvpn');
    input.onchange=showFiles;
    ['dragenter','dragover'].forEach(e=>drop.addEventListener(e,()=>drop.classList.add('over')));
    ['dragleave','drop'].forEach(e=>drop.addEventListener(e,()=>drop.classList.remove('over')));
    async function send(name,text){
      try{
        const r=await fetch('/upload',{method:'POST',headers:{'X-File-Name':encodeURIComponent(name),'Content-Type':'text/plain'},body:text});
        line(r.ok,name,await r.text());
      }catch(e){line(false,name,tr('unreachable'))}
    }
    go.onclick=async()=>{
      const t=$('t').value.trim();
      if(!input.files.length&&!t){line(false,tr('nothing'),tr('nothingMsg'));return}
      out.textContent='';go.disabled=true;go.textContent=tr('sending');
      for(const file of input.files){await send(file.name,await file.text())}
      if(t){await send(($('n').value||'VPN')+'.conf',t)}
      go.disabled=false;go.textContent=tr('send');
    };
    </script></body></html>
    """
}

/// Minimal HTTP/1.1 request parser: enough for the two routes above.
private struct HTTPRequest {
    let method: String
    let path: String
    let headers: [String: String]
    let body: Data
    let contentLength: Int

    init?(_ data: Data) {
        let separator = Data("\r\n\r\n".utf8)
        guard let range = data.range(of: separator),
              let head = String(data: data[..<range.lowerBound], encoding: .utf8) else { return nil }
        let lines = head.components(separatedBy: "\r\n")
        let parts = lines.first?.split(separator: " ") ?? []
        guard parts.count >= 2 else { return nil }
        method = String(parts[0])
        path = String(parts[1])
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            headers[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        self.headers = headers
        contentLength = Int(headers["content-length"] ?? "") ?? 0
        body = data[range.upperBound...]
    }
}

/// The Apple TV's local IPv4 address (Wi-Fi or Ethernet), for the URL shown on screen.
enum LocalAddress {
    static func ipv4() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }
        var candidates: [String: String] = [:]
        for ptr in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = ptr.pointee
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: ifa.ifa_name)
            guard name.hasPrefix("en") else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                candidates[name] = String(cString: host)
            }
        }
        return candidates.sorted { $0.key < $1.key }.first?.value
    }
}
