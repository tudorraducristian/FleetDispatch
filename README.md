# Fleet Dispatch

A simulated car fleet reports over MQTT to a dispatch center with a live map, through a proxy
that can break the network on purpose.

![Live map: car 3 goes through a 15 s tunnel, turns offline, then comes back online with 19 messages recovered from its buffer and none lost](docs/media/demo.gif)

<sub>Car 3 through a 15 s tunnel, sent through the proxy's command port. 2× speed.</sub>

<table>
<tr>
<td align="center"><h2>0 lost</h2>in a 15 s tunnel<br><sub>19 messages replayed from the buffer</sub></td>
<td align="center"><h2>532 ms</h2>mean latency under a 500 ± 200 ms delay<br><sub>no message out of order</sub></td>
<td align="center"><h2>6.6 s</h2>to detect a silent 10 s outage<br><sub>through the MQTT keepalive</sub></td>
</tr>
</table>

3 runs each, on one laptop, through the network proxy (the delay: one 60 s run).
[Full measurements →](docs/articol/masuratori.md) (in Romanian)

## How it works

```mermaid
flowchart LR
    C["C · Simulator<br>10 cars, MQTT clients"] -- "MQTT :1884" --> P["P · Proxy<br>breaks the network on command"]
    P -- "MQTT :1883" --> A["A · Broker<br>Mosquitto"]
    A -- MQTT --> S["S · Server<br>Spring Boot + MySQL"]
    S -- "REST + WebSocket :8080" --> W["W · Web UI<br>Vue, live map"]
    S -- "orders :1885" --> P
```

- Every car publishes telemetry once per second. While it is disconnected, it keeps the
  messages in an on-board buffer of 300 and sends them, in order, once it is back.
- The car reconnects with exponential backoff: 1, 2, 4 s and so on, up to 30 s, with ±20%
  jitter, so ten cars leaving a tunnel do not reconnect all at once.
- The proxy sits between the cars and the broker. On command it adds delay, limits the
  bandwidth, opens a *tunnel* that drops the connection, or a *black hole* that keeps it open
  but silent. Only the keepalive (5 s) can tell that a black hole is there.
- The broker publishes each car's Last Will, `offline`, when its connection dies. The server
  counts lost and recovered messages from the sequence numbers and raises alarms for zone
  exits, speeding and cars offline for too long.
- The dispatcher sees all of it live: the car turns grey, its route is dotted where it came
  from the buffer and has a gap where messages were lost.

The design and the measurements are written up as a paper:
[docs/articol/articol.md](docs/articol/articol.md).

## Run it

On Windows. You need:

- **JDK 21.** Maven comes with the project, through `mvnw.cmd`.
- **MySQL 8.4,** running as a service. Create the database and its user once, with the MySQL
  root password:

  ```powershell
  Get-Content mysql\creeaza-baza.sql | & "C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe" -h 127.0.0.1 -u root -p
  ```

  The server creates the tables on its first start.
- **Mosquitto,** installed in `C:\Program Files\mosquitto` (tested with 2.1.2). It does not
  need to run as a service; the project starts it with its own configuration.
- **Node.js,** then once: `cd web; npm install`.
- **An internet connection,** for the map tiles.

Then double-click `porneste.cmd`. It opens a window for each part, in order (broker, proxy,
server, web UI, then the simulator) and opens http://127.0.0.1:5173.

**First login.** On its first start the server creates the `admin` account and prints its
password once in the server window, as a `WARN` line. Log in with it, then change it under
Setări. The UI is in Romanian.

**Break the network.** From the Rețea page, or by typing orders to the proxy:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File unelte\ordine.ps1 -Ordine "TUNEL masina-3 15"
```

Other orders: `GAURA masina-5 10` (black hole), `INTARZIERE TOATE 500 200` (delay),
`BANDA masina-1 2` (bandwidth, in kbps), `NORMAL TOATE`, `STARE`.

The full course guide, with each part started by hand, the phone setup and the HiveMQ CE
fallback, is in Romanian: [docs/README.ro.md](docs/README.ro.md).

## Results

Measured on 26 October 2026 on one laptop with Mosquitto 2.1.2, three runs of each outage.
The mean is shown, with the range in parentheses.

| Experiment | Lost | Recovered | Offline (s) | Latency while active |
|---|---|---|---|---|
| E1 · tunnel, 15 s | 0 | 19 (18–20) | 17.7 (17–18) | no live message |
| E2 · black hole, 10 s | 6.3 (6–7) | 3.7 (3–4) | 3 | at most one live message |
| E3 · black hole, 4 s | 0 | 0 | 0 | mean 1983 ms, p95 up to 4124 ms |
| E4 · delay 500 ± 200 ms, 60 s | 0 | 0 | 0 | mean 532 ms, p95 700 ms |

- **E1:** a tunnel closes the connection at once, so the car knows it is offline and loses
  nothing.
- **E2:** a black hole looks alive until the keepalive closes it, after about 6.6 s. What the
  car sent until then is lost; the rest comes from the buffer.
- **E3:** a hole shorter than the keepalive limit loses nothing; the messages wait in the hole
  and arrive late.
- **E4:** the delay shows fully in the latency, without reordering and without sending any car
  to its buffer.

What decides the loss of QoS 0 telemetry is whether the outage is visible to the car, not how
long it lasts. Raw data, queries and the measuring script: [docs/articol/](docs/articol/).

## How it was built

We built this project as a team of two, for the Computer Networks course at the Technical
University of Cluj-Napoca, with Claude Code (Anthropic) as a coding partner.

- We set the goal and made the design decisions, recorded in [docs/design/](docs/design/).
- Claude wrote much of the code; we reviewed it, ran it and tested it.
- The results above were measured on a laptop, with the full system running.

## Team

- **Tudor-Cristian Radu** ([tudorraducristian](https://github.com/tudorraducristian)): the
  simulator, the server with MySQL and the map, the network proxy, login, accounts and
  settings, the UI redesign, the paper, the slides and the user manual.
- **Teuca Razvan** ([TeucaRazvan](https://github.com/TeucaRazvan)): the car's buffer and reconnection, the
  dispatcher's commands, the alarms, the live statistics and the route history in the UI.

## Built with

Java 21 · Spring Boot · HiveMQ MQTT Client · Mosquitto · MySQL 8.4 · Vue 3 · Vuetify ·
Leaflet with OpenStreetMap · Vite · Maven

## Repository layout

- `simulator/`: the ten cars, each with its engine, radio and buffer.
- `proxy/`: the TCP proxy that degrades each car's connection on command.
- `server/`: the dispatch server: MQTT, MySQL, REST, WebSocket and the alarm rules.
- `web/`: the dispatcher's web UI.
- `mosquitto/`, `hivemq/`, `mysql/`: broker configurations and the database setup.
- `date/`, `unelte/`: the cars' routes through Cluj-Napoca and the tools that make them;
  the proxy order tool.
- `docs/`: the course guide, the design, the test and presentation scripts, the paper, the
  slides, the manual and the measurements, all in Romanian except the paper.
- `porneste.cmd`: starts everything on Windows.

## License

All rights reserved by the authors.
