# Publicação automática no itch.io

Toda vez que um push no `main` mexe no jogo (`scripts/`, `scenes/`, `assets/`, `shaders/`, `tests/`,
`project.godot` ou `export_presets.cfg`), o GitHub Actions (`.github/workflows/itch.yml`):

1. baixa o Godot 4.8 e os export templates (`tools/fetch_godot.py`; fica em cache nas próximas vezes);
2. roda os testes (`tests/test_rules.gd`, `test_ai.gd`, `test_run.gd`). **Se algum falhar, para aqui e nada é publicado**;
3. exporta web, Windows e Linux (`tools/export.sh`);
4. guarda os três zips na própria execução (aba **Actions**, por 14 dias);
5. envia para o itch.io com o **butler**, a ferramenta oficial do itch. Ele substitui os arquivos de lá pelos novos
   (só manda o que mudou) e marca a versão como `0.9-<commit>`.

Mudanças só em `docs/`, no README ou nas imagens da página não geram build.
Também dá para rodar na mão: aba **Actions** → **Build e itch.io** → **Run workflow**.

## Configurar (uma vez só)

### 1. Chave da API do itch
No itch.io: **Settings → API keys** (`https://itch.io/user/settings/api-keys`) → **Generate new API key**.
Copie a chave. Ela dá acesso à sua conta: não cole em chat nem em arquivo do repositório.

### 2. Guardar no GitHub
No repositório: **Settings → Secrets and variables → Actions**.
- Aba **Secrets** → **New repository secret**
  - Name: `BUTLER_API_KEY`
  - Secret: a chave do passo 1
- Aba **Variables** → **New repository variable**
  - Name: `ITCH_GAME`
  - Value: `usuario/jogo`, tirado do endereço da página. Por exemplo, para `https://fulano.itch.io/remorse`
    o valor é `fulano/remorse`.

### 3. Primeira publicação
Rode o workflow (push ou **Run workflow**). O butler cria três arquivos na página do jogo, um por canal:
`html5`, `windows` e `linux`. Depois, uma vez só, em **Edit game → Uploads**:
- no arquivo do canal **html5**, marque **This file will be played in the browser**;
- apague os zips antigos que você enviou à mão (senão aparecem duplicados).

Das próximas vezes o butler atualiza esses mesmos arquivos, e as marcações continuam valendo.

## Quando algo dá errado
- **Teste falhou:** a execução fica vermelha na aba Actions (e o GitHub manda e-mail). O itch continua com a
  versão anterior. O log mostra qual verificação falhou.
- **Aviso "nada foi enviado ao itch.io":** falta o segredo `BUTLER_API_KEY` ou a variável `ITCH_GAME`.
- **butler recusou:** confira se `ITCH_GAME` bate com o endereço da página e se a chave não foi apagada no itch.

## Rodar o mesmo build no seu computador
```
python3 tools/fetch_godot.py
tools/ci.sh ~/.cache/remorse-godot/godot
```
Os zips saem em `dist/`.
