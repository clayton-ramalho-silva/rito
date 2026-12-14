# Instalação do Rito com Docker

Este procedimento instala o Rito numa VPS Linux com Docker Compose, PostgreSQL e HTTPS automático pelo Caddy. Os
comandos de Compose devem ser executados na raiz do projeto.

## Passo a passo para uma VPS nova

### 1. Prepare domínio e VPS

1. Escolha um domínio ou subdomínio, por exemplo `rito.seudominio.com.br`.
2. No DNS, crie um registro `A` apontando para o IPv4 público da VPS. Se houver um registro `AAAA`, confirme que a
   VPS também aceita conexões IPv6; caso contrário, remova-o para evitar falhas de acesso.
3. Use uma VPS Linux suportada pelo Docker Engine, com recursos compatíveis com o tamanho e uso esperado do escritório.
4. No firewall da VPS e no firewall/rede do provedor, libere **80/tcp, 443/tcp e 443/udp**. Libere também SSH apenas
   conforme a política de acesso da VPS. Não exponha as portas do PostgreSQL ou da API.

O Caddy só consegue emitir e renovar o certificado se o domínio resolver para a VPS e as portas necessárias estiverem
acessíveis pela Internet.

### 2. Instale Docker Engine e Compose

Instale o Docker Engine e o plugin Docker Compose seguindo a documentação oficial para a distribuição Linux da VPS:
[docs.docker.com/engine/install](https://docs.docker.com/engine/install/). Depois, confirme que ambos estão disponíveis:

```sh
docker --version
docker compose version
```

Execute os próximos comandos com um usuário autorizado a administrar o Docker. Pertencer ao grupo `docker` equivale,
na prática, a ter privilégios de root; não inclua usuários não confiáveis nesse grupo.

### 3. Coloque o projeto na VPS

Instale o Git se necessário e obtenha o código por um meio confiável (por exemplo, clone o repositório privado ou
transfira uma versão revisada). Use a URL real do repositório no lugar do exemplo:

```sh
sudo mkdir -p /opt/rito
sudo chown "$USER":"$(id -gn)" /opt/rito
git clone <URL_DO_REPOSITORIO> /opt/rito/app
cd /opt/rito/app
```

Se o projeto já estiver na VPS, entre na pasta que contém `compose.yaml`. Os Dockerfiles usam a raiz do projeto como
contexto de build. A imagem `rito-api` contém a API Node.js 24 e escuta na porta 3000 dentro do container. A imagem
`rito-web` compila o painel e inclui o Caddy, que serve o painel e a landing e encaminha `/api/*` para `api:3000`.

### 4. Configure os segredos

Crie o arquivo de ambiente a partir do exemplo e restrinja as permissões:

```sh
cp deploy/.env.docker.example .env
chmod 600 .env
nano .env
```

Gere valores aleatórios novos. Execute cada comando e copie o resultado para a variável correspondente no `.env`:

```sh
openssl rand -hex 32
node -e "console.log(require('node:crypto').randomBytes(32).toString('base64'))"
```

Configure no `.env`:

- `RITO_DOMINIO`: domínio sem protocolo, por exemplo `rito.seudominio.com.br`.
- `RITO_URL_PUBLICA`: URL completa com HTTPS, por exemplo `https://rito.seudominio.com.br`.
- `POSTGRES_ADMIN_PASSWORD` e `RITO_DB_PASSWORD`: senhas diferentes; gere uma para cada uma com `openssl rand -hex 32`.
- `RITO_CHAVE_SEGREDOS`: valor Base64 gerado pelo comando Node acima.
- `RITO_CHAVE_BACKUP`: outra chave aleatória hexadecimal. Guarde uma cópia segura fora da VPS.
- `RITO_IMAGE_TAG`: mantenha `local` na primeira instalação.
- `RITO_BIND_ADDRESS`: mantenha `0.0.0.0` para acesso público; deixe as portas padrão `80` e `443`, salvo se houver uma necessidade específica.
- `APP_TIMEZONE`: ajuste se necessário. As integrações externas são opcionais; mantenha `DATAJUD_API_KEY` vazia se não for usar.

`RITO_DOMINIO` e `RITO_URL_PUBLICA` devem corresponder ao mesmo domínio. Não reutilize os valores de exemplo e não
compartilhe o `.env`. As chaves de segredos e de backup são importantes para recuperar dados cifrados: mantenha cópias
em um cofre fora do servidor.

### 5. Construa e inicie os serviços

Na raiz do projeto, valide a configuração e inicie os containers:

```sh
docker compose config --quiet
docker compose up -d --build
docker compose ps
```

Na primeira inicialização, o PostgreSQL é preparado e a API executa as migrações. Confira os logs e aguarde os serviços
ficarem saudáveis:

```sh
docker compose logs --tail=100 db api web
docker compose ps
```

Quando o DNS estiver propagado e o Caddy concluir a emissão do certificado, acesse `https://` seguido do domínio
configurado. O acesso HTTP deve redirecionar para HTTPS. Confirme no navegador que o certificado é válido.

### 6. Crie a primeira conta e valide o acesso

Abra o endereço HTTPS, acesse o fluxo de cadastro e crie a conta inicial do escritório. O cadastro inicial é fechado
depois da criação da primeira conta. Guarde as credenciais de acesso em local seguro.

Confirme que o painel carrega e que é possível entrar e sair da conta. O WhatsApp usa o simulador por padrão; para
conectar um provedor real, configure-o somente depois de validar a instalação e siga as instruções específicas do
provedor.

### 7. Configure e teste os backups

Faça um backup inicial e siga a seção [Backup diário](#backup-diário) para agendamento, cópia externa e retenção.
Antes de colocar dados reais no sistema, confirme que o arquivo de backup foi criado e copiado para fora da VPS.

## Como o Compose protege e persiste os dados

O Compose mantém PostgreSQL e API sem portas públicas; apenas o Caddy publica portas. O banco fica numa rede interna
separada, e a API usa `TRUST_PROXY=1` e cookies seguros atrás do Caddy. PostgreSQL, documentos, sessões do WhatsApp e
estado/certificados do Caddy ficam em volumes nomeados. `docker compose down` preserva esses volumes;
**não use `docker compose down -v`**, pois isso apaga os dados persistentes.

O script `deploy/db-init/010-roles.sh` cria o login de migração `rito` com `BYPASSRLS` e concede a ele o papel
`rito_app`, sem privilégios de bypass, usado pela aplicação. O script só roda quando o volume do PostgreSQL é criado
pela primeira vez. Alterar senhas no `.env` depois da instalação não altera automaticamente os papéis no banco.

Não monte o `.env` dentro da imagem nem inclua credenciais nos argumentos de build. Configure segredos em tempo de
execução. O `.dockerignore` exclui arquivos de ambiente e dados locais do contexto de build.

Para validar localmente sem TLS, configure `RITO_DOMINIO=:8080` e ajuste as portas publicadas para não colidirem com
outros serviços. Essa configuração é apenas para teste; não a use como endereço de produção.

## Backup diário

A imagem da API inclui as ferramentas PostgreSQL 16 e `tar` usadas pelo backup cifrado do Rito. O script abaixo cria o
arquivo `.ritobkp` no volume `backups`, copia-o para `./backups` no host com permissão restrita e gera um checksum:

```sh
./deploy/backup-docker.sh
```

Para agendar diariamente às 03:00, adicione uma tarefa ao cron do usuário que administra o Docker, ajustando o caminho
da instalação:

```cron
0 3 * * * cd /opt/rito/app && ./deploy/backup-docker.sh >> /var/log/rito-backup.log 2>&1
```

Copie os `.ritobkp` e seus `.sha256` para armazenamento fora da VPS e confira o checksum após a cópia
(`cd backups && sha256sum -c arquivo.ritobkp.sha256`). Mantenha
`RITO_CHAVE_BACKUP` e `RITO_CHAVE_SEGREDOS` em um cofre separado do servidor. O backup cifrado contém PostgreSQL e
documentos privados; não contém as sessões do WhatsApp, que precisarão ser pareadas novamente se forem perdidas, nem
os certificados do Caddy, que serão emitidos novamente.

O script não apaga backups automaticamente. Defina uma retenção compatível com as obrigações do escritório e não
remova a única cópia local antes de confirmar a cópia externa.

## Restaurar em uma instalação limpa

A restauração exige um banco vazio e um volume de documentos vazio; ela não apaga nem mistura dados existentes. Use uma
VPS nova ou volumes novos e tenha o `.ritobkp`, `RITO_CHAVE_BACKUP` e a mesma `RITO_CHAVE_SEGREDOS` da instalação
original:

```sh
docker compose build api
docker compose up -d db
docker compose ps db                 # aguarde o estado healthy
mkdir -p backups
chmod 700 backups
chmod 644 backups/arquivo.ritobkp    # somente o arquivo cifrado; a pasta continua privada
docker compose run --rm --no-deps \
  --volume "$PWD/backups/arquivo.ritobkp:/tmp/rito.ritobkp:ro" \
  api npm run restaurar -- /tmp/rito.ritobkp
chmod 600 backups/arquivo.ritobkp
docker compose up -d api web
docker compose logs -f api
```

O comando de restauração confere a autenticação do arquivo e o SHA-256 de cada documento antes de concluir. A API
aplicará migrações posteriores ao backup ao iniciar. Confirme `healthy` em `docker compose ps` e valide o login e os
dados pelo domínio antes de considerar a recuperação concluída. Preserve a instalação antiga até essa validação; para
um servidor já em uso, não tente restaurar sobre o banco ou volume de documentos ativo.

## Atualizar e reverter

Antes de atualizar, execute e copie para fora da VPS um backup verificado. Use um valor exclusivo em `RITO_IMAGE_TAG`
para cada versão (por exemplo, o identificador do commit), depois construa e suba as imagens:

```sh
docker compose build api web
docker compose up -d api web
docker compose ps
docker compose logs -f api
```

Para reverter somente a aplicação, restaure o valor anterior de `RITO_IMAGE_TAG` e suba os containers com a imagem já
construída anteriormente. Migrações de banco podem não ser compatíveis com uma versão anterior; se houve alteração de
esquema, a reversão segura é restaurar o backup em uma instalação/volumes limpos, validar e só então fazer a troca.
