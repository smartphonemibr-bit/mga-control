# MGA Control — App Android para Technicolor / Vantiva MGA5331CLB

Aplicativo mobile em **Flutter (Android)** para monitorar, diagnosticar e gerenciar o roteador 5G/Wi-Fi 6 **Technicolor MGA5331CLB** no endereço padrão `http://192.168.0.1` (configurável nas opções do app).

## Download direto (APK Android)

- **Celulares Android modernos (64 bits — recomendado):** [MGA-Control-v1.0.0-arm64-v8a.apk (18,9 MB)](https://github.com/smartphonemibr-bit/mga-control/raw/release-apk/MGA-Control-v1.0.0-arm64-v8a.apk)
- **Celulares mais antigos (32 bits):** [MGA-Control-v1.0.0-armeabi-v7a.apk (16,6 MB)](https://github.com/smartphonemibr-bit/mga-control/raw/release-apk/MGA-Control-v1.0.0-armeabi-v7a.apk)
- **Emuladores / x86_64:** [MGA-Control-v1.0.0-x86_64.apk (20,3 MB)](https://github.com/smartphonemibr-bit/mga-control/raw/release-apk/MGA-Control-v1.0.0-x86_64.apk)
- **Checksums SHA-256:** [SHA256SUMS.txt](https://github.com/smartphonemibr-bit/mga-control/raw/release-apk/SHA256SUMS.txt)

> Ao abrir o APK no Android, permita a instalação de fontes desconhecidas se solicitado.

## Funcionalidades

- **Painel (Dashboard)**: Status em tempo real do gateway (`192.168.0.1`), latência HTTP, IP local do celular, contagem de dispositivos e **guia de cores do LED frontal do MGA5331**.
- **Dispositivos**:
  - Varredura real da sub-rede local (`192.168.0.0/24`) via sondagem TCP paralela e resolução DNS reversa.
  - Filtros (`Todos`, `Ativos`, `Bloqueados`, `Prioridade`) e busca por nome/IP/fabricante.
  - Regras salvas localmente no app: apelido personalizado, marcação de bloqueio, prioridade (QoS) e meta de limite de banda (Mbps).
  - *Quando o celular está fora do Wi-Fi do roteador*, exibe exemplos claramente marcados como **DEMO**.
- **Redes Wi-Fi & QR Code**:
  - Perfis para **5 GHz (Wi-Fi 6)**, **2.4 GHz (Wi-Fi 6)** e **Rede de Visitantes**.
  - Exibir/ocultar/copiar senha e **gerador de QR Code instantâneo** (`WIFI:T:WPA;...`).
- **Diagnóstico & Reinício**:
  - Teste real de **Ping e Latência** (ICMP nativo com fallback TCP), gráfico RTT ao vivo, média, jitter e perda de pacotes.
  - **Sondagem HTTP do Gateway**: identifica status HTTP, título HTML, servidor, método de autenticação e presença de API `OpenWrt / ubus`.
  - Autenticação opcional em sessão `ubus` (senha mantida apenas na memória da sessão) e comando de **reinício do roteador** (via `ubus` quando disponível, ou atalho direto para o Painel Web oficial).
- **Painel Web embutido (`192.168.0.1`)**:
  - Abre a interface oficial do MGA5331CLB dentro do app com suporte a HTTP local (`network_security_config.xml`), barra de navegação, alternância modo celular/desktop e botão para abrir no navegador externo.

## Nota importante sobre compatibilidade

O firmware do **MGA5331CLB** varia conforme a operadora e não possui uma API REST pública oficial documentada. Por isso:
- **Funcionam diretamente na rede real**: sondagem HTTP do gateway, varredura de dispositivos na LAN, ping/latência/jitter, QR Code Wi-Fi e painel web oficial embutido.
- **Alterações definitivas no roteador** (troca real de senha do Wi-Fi, bloqueio permanente por MAC, limite de banda no roteador e reinício quando não houver `ubus`) são concluídas com segurança através da aba **Painel Web** apontando para `http://192.168.0.1`.
- Nenhuma senha de administrador do roteador é salva em disco pelo app.

## Como compilar e executar

```bash
cd mga_router_app
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

O APK compilado fica em:
`build/app/outputs/flutter-apk/app-release.apk`

> Para desenvolvimento ou depuração em um celular conectado via USB, execute `flutter run`.
