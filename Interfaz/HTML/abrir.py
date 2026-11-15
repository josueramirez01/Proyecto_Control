"""Servidor local de la interfaz. Cerrar esta consola detiene el servidor."""
from functools import partial
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import webbrowser

if __name__ == '__main__':
    carpeta = Path(__file__).resolve().parents[2]
    servidor = ThreadingHTTPServer(('127.0.0.1', 0), partial(SimpleHTTPRequestHandler, directory=str(carpeta)))
    url = f'http://127.0.0.1:{servidor.server_port}/Interfaz/HTML/index.html'
    print('Interfaz local. Usa Chrome o Edge para conectar el emisor.\n' + url, flush=True)
    webbrowser.open(url)
    try:
        servidor.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        servidor.server_close()
