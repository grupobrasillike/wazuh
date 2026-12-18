# Deploy do Wazuh 5.0.0 em um servidor

Esta pasta sobe a stack oficial single-node: manager, indexer e dashboard.
O código em `main` deste repositório é `5.1.0-alpha0` e não entra na imagem
de produção. O servidor usa as imagens `wazuh/*:5.0.0`.

## Requisitos do servidor

- Linux amd64 ou arm64
- 4 CPU, 8 GB de RAM, 50 GB de disco
- Portas `443`, `1514`, `1515`, `1517` e `55000`
- Usuário SSH com `sudo`

## Secrets do GitHub

Cadastre em **Settings → Secrets and variables → Actions**:

| Secret | Uso |
|---|---|
| `WAZUH_DEPLOY_HOST` | IP ou DNS do servidor |
| `WAZUH_DEPLOY_USER` | usuário SSH |
| `WAZUH_DEPLOY_SSH_KEY` | chave privada SSH completa |
| `WAZUH_AGENT_SAN` | IP ou DNS que os agentes vão usar |
| `WAZUH_API_SAN` | opcional; se vazio, usa o mesmo valor de `WAZUH_AGENT_SAN` |
| `WAZUH_DEPLOY_PORT` | opcional; padrão `22` |

Crie também o environment `production` em **Settings → Environments**.

## Subir pelo GitHub Actions

1. Faça push desta pasta para `main`.
2. Abra **Actions → CD - Deploy Wazuh single-node**.
3. Execute o workflow. Na primeira vez, deixe o bootstrap ligado.

O pipeline copia `deploy/` para `/opt/wazuh`, gera certificados e senhas só
na primeira execução e espera os três containers ficarem `healthy`.

## Subir direto no servidor

```bash
sudo bash /opt/wazuh/scripts/bootstrap-server.sh
sudo WAZUH_AGENT_SAN=<IP_OU_DNS> bash /opt/wazuh/scripts/deploy.sh
```

Dashboard: `https://<IP_OU_DNS>`  
Usuário: `admin`  
Senha:

```bash
sudo grep '^WAZUH_INDEXER_ADMIN_PASSWORD=' /opt/wazuh/config/credentials/indexer.env | cut -d= -f2-
```

Guarde `/opt/wazuh/wazuh-ca/` e `/opt/wazuh/config/credentials/`. Sem esses
arquivos não dá para reemitir certificados nem recuperar a senha inicial.

## Portas

| Porta | Função |
|---|---|
| 443 | Dashboard HTTPS |
| 1517 | Agentes 5.x |
| 1514 | Agentes 4.x |
| 1515 | Matrícula de agentes 4.x |
| 55000 | API do manager |
