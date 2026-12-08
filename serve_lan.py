#!/usr/bin/env python3
"""G6L11 局域网课堂服务（HTTPS 自签，不改 server.py 的路由与鉴权）。

- 学生端  https://<局域网IP>:8911/
- 教师端  https://<局域网IP>:8911/teacher
- 数据    <项目>/data/g6l11.sqlite3
- 关闭    Ctrl+C 或关闭窗口

环境变量：
  G6L11_LAN_PORT   默认 8911（同时兼容 G6L11_PORT）
  G6L11_LAN_HOST   默认 0.0.0.0
  G6L11_DATA_DIR   默认 <项目>/data
  G6L11_TEST_MODE  默认 1（虚构 8 人名单）；0 需 private/roster.json 314 人
  G6L11_SCHEME     默认 https；设为 http 走明文（仅本机调试用）
"""
from __future__ import annotations

import os
import socket
import ssl
import subprocess
import sys
from http.server import ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))

from server import FORBIDDEN_PORTS, Application, Handler, warm_gzip  # noqa: E402


def lan_ips() -> list[str]:
    ips: list[str] = []
    try:
        host = socket.gethostname()
        for info in socket.getaddrinfo(host, None, socket.AF_INET):
            ip = info[4][0]
            if ip not in ips and not ip.startswith("127."):
                ips.append(ip)
    except OSError:
        pass
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        if ip not in ips and not ip.startswith("127."):
            ips.insert(0, ip)
    except OSError:
        pass
    return ips


def ensure_certs(cert_dir: Path) -> tuple[Path, Path]:
    cert_dir.mkdir(parents=True, exist_ok=True)
    cert_file = cert_dir / "cert.pem"
    key_file = cert_dir / "key.pem"
    if cert_file.is_file() and key_file.is_file():
        return cert_file, key_file
    print("首次启动：生成校内自签证书 →", cert_dir, flush=True)
    ips = lan_ips()
    san = "DNS:localhost,IP:127.0.0.1" + "".join(",IP:%s" % ip for ip in ips[:8])
    cmd = [
        "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
        "-keyout", str(key_file), "-out", str(cert_file), "-days", "825",
        "-subj", "/CN=g6l11-classroom/O=School LAN/C=CN",
        "-addext", "subjectAltName=" + san,
    ]
    try:
        subprocess.run(cmd, check=True, capture_output=True, text=True)
    except (OSError, subprocess.CalledProcessError) as exc:
        print("带 SAN 生成失败，退回基础自签：", exc, flush=True)
        subprocess.run(
            ["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
             "-keyout", str(key_file), "-out", str(cert_file), "-days", "825",
             "-subj", "/CN=localhost"],
            check=True,
        )
    return cert_file, key_file


class TlsThreadingHTTPServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True
    request_queue_size = 256
    ssl_context: ssl.SSLContext | None = None

    def get_request(self):
        sock, addr = super().get_request()
        if self.ssl_context is None:
            return sock, addr
        # 握手推迟到工作线程，避免 accept 被慢客户端卡住
        return self.ssl_context.wrap_socket(sock, server_side=True, do_handshake_on_connect=False), addr

    def finish_request(self, request, client_address):
        try:
            super().finish_request(request, client_address)
        except (ssl.SSLError, ConnectionResetError, BrokenPipeError, TimeoutError, OSError):
            pass

    def handle_error(self, request, client_address):
        # 学生误用 http:// 或中途关页时，不刷屏 traceback
        pass


def main() -> None:
    host = os.environ.get("G6L11_LAN_HOST") or os.environ.get("G6L11_HOST") or "0.0.0.0"
    port = int(os.environ.get("G6L11_LAN_PORT") or os.environ.get("G6L11_PORT") or "8911")
    if port in FORBIDDEN_PORTS:
        raise SystemExit("refusing classroom port %d" % port)
    scheme = (os.environ.get("G6L11_SCHEME") or "https").lower()
    data_dir = os.environ.get("G6L11_DATA_DIR") or str(ROOT / "data")
    os.makedirs(data_dir, exist_ok=True)
    test_mode = os.environ.get("G6L11_TEST_MODE", "1") not in {"0", "false", "no"}
    formal = os.environ.get("G6L11_FORMAL", "0") in {"1", "true", "yes"}
    if formal and test_mode:
        raise SystemExit("refuse formal roster while G6L11_TEST_MODE=1")

    print("预热静态资源（gzip + 共享缓存）…", flush=True)
    warm_gzip()
    app = Application(data_dir, test_mode=test_mode, formal=formal)

    class Bound(Handler):
        pass

    Bound.app = app
    httpd = TlsThreadingHTTPServer((host, port), Bound)

    if scheme == "https":
        cert_file, key_file = ensure_certs(ROOT / "certs")
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(certfile=str(cert_file), keyfile=str(key_file))
        try:
            ctx.set_alpn_protocols(["http/1.1"])
        except NotImplementedError:
            pass
        httpd.ssl_context = ctx

    ips = lan_ips()
    primary = ips[0] if ips else "127.0.0.1"
    print("=" * 62, flush=True)
    print("  六年级第11课《通过反馈知效果》 服务已启动", flush=True)
    print("  协议：%s    测试模式：%s    课堂可用：否" % (scheme.upper(), "是" if test_mode else "否"), flush=True)
    print("  学生端：%s://%s:%d/" % (scheme, primary, port), flush=True)
    print("  教师端：%s://%s:%d/teacher" % (scheme, primary, port), flush=True)
    if scheme == "https":
        print("  首次打开：点「高级」→「继续前往」（自签证书，一次性）", flush=True)
    print("  首屏传输：gzip + 内存共享缓存（约 25MB，未压缩约 53MB）", flush=True)
    print("  数据目录：%s" % data_dir, flush=True)
    print("  停止服务：本窗口 Ctrl+C，或直接关闭窗口", flush=True)
    print("=" * 62, flush=True)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()
