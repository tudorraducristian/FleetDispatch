# Porneste tot proiectul: broker, proxy, server, UI, simulator, apoi deschide UI-ul.
$p = $PSScriptRoot
function Porneste($titlu, $cmd) {
  Start-Process powershell -WorkingDirectory $p -ArgumentList '-NoExit', '-Command', "`$host.UI.RawUI.WindowTitle='$titlu'; $cmd"
}
Porneste 'A broker' "& 'C:\Program Files\mosquitto\mosquitto.exe' -c mosquitto\mosquitto.conf -v"
Porneste 'P proxy' ".\mvnw.cmd -q -pl proxy compile exec:java"
Porneste 'S server' ".\mvnw.cmd -q -pl server spring-boot:run"
Porneste 'W web' "Set-Location web; npm run dev"
Start-Sleep 25
Porneste 'C simulator' ".\mvnw.cmd -q -pl simulator compile exec:java"
Start-Process "http://127.0.0.1:5173"
