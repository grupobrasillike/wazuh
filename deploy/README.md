# Deploy do Wazuh 5.0.0 em um servidor

Esta pasta sobe a stack oficial single-node: manager, indexer e dashboard.
O código em `main` deste repositório é `5.1.0-alpha0` e não entra na imagem
de produção. O servidor usa as imagens `wazuh/*:5.0.0`.

O deploy usa um **self-hosted runner**: o agente do GitHub Actions fica no
próprio servidor e coleta o job quando há atualização em `main`.

## Requisitos do servidor

- Linux amd64 ou arm64
- 4 CPU, 8 GB de RAM, 50 GB de disco
- Portas `443`, `1514`, `1515`, `1517` e `55000`
- Usuário do runner com `sudo` sem senha

## Secrets do GitHub

Cadastre em **Settings → Secrets and variables → Actions**:

| Secret | Uso |
|---|---|
| `WAZUH_AGENT_SAN` | IP ou DNS que os agentes vão usar |
| `WAZUH_API_SAN` | opcional; se vazio, usa o mesmo valor de `WAZUH_AGENT_SAN` |

Não é necessário cadastrar host, usuário ou chave SSH. O runner já está no servidor.

Crie também o environment `production` em **Settings → Environments**.

## Instalar o runner no servidor

1. No GitHub, abra **Settings → Actions → Runners → New self-hosted runner**.
2. Escolha Linux e a arquitetura do servidor.
3. No servidor, execute os comandos que o GitHub mostrar, até o `config.sh`.
4. No `config.sh`, acrescente o label `wazuh`:

```bash
./config.sh --url https://github.com/Br-Like/wazuh --token TOKEN_DO_GITHUB --labels wazuh
```

5. Instale o runner como serviço:

```bash
sudo ./svc.sh install
sudo ./svc.sh start
```

6. Confirme em **Settings → Actions → Runners** que o status está **Idle**.

O usuário do serviço precisa de `sudo` sem senha, porque o deploy grava em `/opt/wazuh` e sobe o Docker.

## Como a atualização chega no servidor

1. Você faz push em `main` alterando `deploy/` ou este workflow.
2. O GitHub cria o job **CD - Deploy Wazuh single-node**.
3. O runner no servidor coleta o job, baixa o repositório e atualiza `/opt/wazuh`.
4. Certificados e senhas da primeira instalação são preservados.
5. A stack sobe de novo e o healthcheck espera os containers `healthy`.

Também dá para disparar na mão em **Actions → CD - Deploy Wazuh single-node**.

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
