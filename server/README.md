# Servidor online de A-Loan

Sirve el juego en el navegador y conecta a los jugadores de web, PC y Android (salas de hasta 4).

En el VPS (Debian/Ubuntu, con ngrok ya configurado):

    ./server/instalar.sh

Para actualizar: `git pull && ./server/instalar.sh`.
Los jugadores eligen personaje y entran desde "Multijugador". El servidor y el juego deben ser de la misma versión.
Juego: https://pointy-earthen-museum.ngrok-free.dev
Estado: https://pointy-earthen-museum.ngrok-free.dev/health
Registros: `journalctl -u daemon-relay -u daemon-ngrok -n 50`
