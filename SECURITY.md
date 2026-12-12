# 🛡️ Política de Segurança & Verificação de Autenticidade — Lumina Studio

**Autor oficial:** `lzteamproject`

---

## ✅ Como verificar se o instalador é 100% original

Toda Release oficial do **Lumina Studio** acompanha o arquivo **`SHA256SUMS.txt`** contendo o hash criptográfico **SHA-256** de cada binário publicado (`LuminaStudio-Setup-v*.exe` e `PulseLyrics-YTM-Extension-v*.zip`).

Antes de executar o instalador, você pode confirmar a autenticidade pelo PowerShell:

```powershell
Get-FileHash .\LuminaStudio-Setup-v1.0.0.exe -Algorithm SHA256
```

Compare o valor retornado com o hash publicado em `SHA256SUMS.txt` na aba **Releases** oficial deste repositório. Se o hash for idêntico, o arquivo não sofreu nenhuma alteração.

---

## 🔒 Privacidade e Arquitetura Segura

- **Zero telemetria e zero coleta de dados:** o Lumina Studio não coleta informações pessoais, credenciais, arquivos ou histórico de uso.
- **100% código aberto e auditável:** todos os scripts do app e do instalador estão disponíveis em texto legível neste repositório.
- **Comunicação estritamente local (`127.0.0.1`):** a *PulseLyrics Bridge* escuta apenas na interface loopback local do próprio computador — nunca expõe portas na rede local ou internet.
- **Elevação transparente (UAC):** alterações em chaves de sistema (como `HKLM\SOFTWARE\Windhawk`) sempre solicitam a confirmação nativa do Windows (UAC).
- **Backup automático:** um Ponto de Restauração do Windows e um backup das configurações anteriores do Windhawk são criados antes da instalação.

---

## 🐛 Reportar uma Vulnerabilidade

Se encontrar qualquer falha de segurança, abra uma **Security Advisory** privada na aba *Security* deste repositório no GitHub ou relate o problema com detalhes para correção imediata.
