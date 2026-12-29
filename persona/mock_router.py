"""A FRITZ!Box (49443) and a UniFi console (8443) on localhost. Port 9099 switches the mode."""
import http.server, socketserver, ssl, threading, time, json, random, subprocess, sys, os
d = sys.argv[1]; mode = {"m": "ok"}; t0 = time.time()
def cert(name, key):
    if not os.path.exists(f"{d}/{key}.key"): subprocess.run(["openssl","genrsa","-out",f"{d}/{key}.key","2048"],check=True)
    subprocess.run(["openssl","req","-x509","-new","-key",f"{d}/{key}.key","-out",f"{d}/{name}.pem","-days","300","-subj",f"/CN=fritz.box/O={name}","-addext","subjectAltName=DNS:fritz.box"],check=True)
cert("a","k1"); cert("renewed","k1"); cert("other","k2")
ctxs=[]
class H(http.server.BaseHTTPRequestHandler):
    protocol_version="HTTP/1.1"
    def log_message(self,*a): pass
    def out(self,code,body,ct="application/json"):
        b=body.encode(); self.send_response(code); self.send_header("Content-Type",ct); self.send_header("Content-Length",str(len(b))); self.send_header("Connection","close"); self.end_headers(); self.wfile.write(b); self.close_connection=True
    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length",0)))
        m=mode["m"]
        if m=="down": self.close_connection=True; return
        if m=="upnpoff": return self.out(404,"<html><body>404</body></html>","text/html")
        a=self.headers.get("SOAPAction","").strip('"').split("#")[-1]
        n=int((time.time()-t0)//3)
        random.seed(n)
        if a=="GetCommonLinkProperties": x="<NewLayer1UpstreamMaxBitRate>40000000</NewLayer1UpstreamMaxBitRate><NewLayer1DownstreamMaxBitRate>100000000</NewLayer1DownstreamMaxBitRate>"
        else: x=f"<NewX_AVM_DE_TotalBytesSent64>{n*4000000+1000}</NewX_AVM_DE_TotalBytesSent64><NewX_AVM_DE_TotalBytesReceived64>{n*15000000+1000}</NewX_AVM_DE_TotalBytesReceived64>"
        self.out(200,f'<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><u:{a}Response xmlns:u="urn:x">{x}</u:{a}Response></s:Body></s:Envelope>',"text/xml")
    def do_GET(self):
        if self.server.server_port==9099:
            if self.path=="/firststart":
                import glob
                apps=sorted(glob.glob(os.path.expanduser("~/Library/Developer/Xcode/DerivedData/WellenBieger-*/Build/Products/Debug/WellenBieger.app")),key=os.path.getmtime)
                r=subprocess.run(["open",apps[-1],"--args","-AppleLanguages","(de)","-connections","none"],capture_output=True,text=True)
                print("firststart",apps[-1],r.returncode,r.stderr,flush=True)
                return self.out(200,"{}")
            mode["m"]=self.path.strip("/"); c={"other":("other","k2"),"renewed":("renewed","k1")}.get(mode["m"],("a","k1"))
            if mode["m"] in("other","renewed","ok"): [x.load_cert_chain(f"{d}/{c[0]}.pem",f"{d}/{c[1]}.key") for x in ctxs]
            return self.out(200,"{}")
        if mode["m"]=="down": self.close_connection=True; return
        if self.headers.get("X-API-Key")!="good": return self.out(401,"{}")
        i="11111111-1111-1111-1111-111111111111"
        if self.path.endswith("statistics/latest"): return self.out(200,json.dumps({"uplink":{"rxRateBps":random.randint(1,9)*10**7,"txRateBps":random.randint(1,9)*10**6}}))
        self.out(200,json.dumps({"data":[{"id":i,"internalReference":"default","model":"UDM Pro","features":["gateway"]}]}))
class S(http.server.ThreadingHTTPServer):
    # Without the reverse lookup of the host name, which makes macOS ask for the local network.
    def server_bind(self):
        socketserver.TCPServer.server_bind(self); self.server_name="localhost"; self.server_port=self.server_address[1]
def serve(port,tls):
    s=S(("127.0.0.1",port),H)
    if tls:
        c=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(f"{d}/a.pem",f"{d}/k1.key"); ctxs.append(c)
        s.socket=c.wrap_socket(s.socket,server_side=True,do_handshake_on_connect=False)
    threading.Thread(target=s.serve_forever,daemon=True).start()
serve(49443,True); serve(8443,True); serve(9099,False); print("up",flush=True)
time.sleep(1500)
