# Protótipo Web — Gestão de Streaming de Músicas (Grupo 16)

Aplicação web em **Python + Flask + psycopg2** conectada ao PostgreSQL, com duas telas:
1. **Consultar Catálogo (`/consultar`):** busca parametrizada por título (música ou álbum), artista/compositor, gênero e duração mínima (RF11).
2. **Cadastrar Música (`/inserir`):** inserção transacional de música com artista principal e compositor, acionando os gatilhos RN01, RN03, RN04 e RN05 (RF04, RF05, RF06, RF07).

## Pré-requisitos
- Python 3.10+
- PostgreSQL 14+ com o banco criado (codificação `UTF8`) e os scripts SQL executados em ordem (`01_esquema.sql`, `02_carga.sql`, `05_visoes.sql`, `06_triggers.sql` e `07_indices.sql`; os arquivos `03_verificacao.sql` e `04_consultas.sql` são opcionais para verificação e consultas de relatório).

## Instalação

Acesse a pasta `app/`, crie o ambiente virtual e instale as dependências:

```bash
cd app
python -m venv .venv
```

Ative o ambiente virtual conforme o sistema operacional:
- **Linux / macOS:**
  ```bash
  source .venv/bin/activate
  ```
- **Windows (PowerShell):**
  ```powershell
  .\.venv\Scripts\Activate.ps1
  ```
- **Windows (CMD):**
  ```cmd
  .venv\Scripts\activate.bat
  ```

Instale os pacotes necessários:
```bash
pip install -r requirements.txt
```

## Configuração do banco de dados

Por padrão, o `app.py` conecta usando as seguintes variáveis de ambiente (com valores padrão caso não sejam definidas):

| Variável     | Padrão              | Descrição                     |
|--------------|---------------------|-------------------------------|
| `PGHOST`     | `localhost`         | Endereço do servidor Postgres |
| `PGPORT`     | `5432`              | Porta do PostgreSQL           |
| `PGDATABASE` | `streaming_musicas` | Nome do banco de dados        |
| `PGUSER`     | `postgres`          | Usuário do banco              |
| `PGPASSWORD` | `postgres`          | Senha do usuário              |

Caso o nome do seu banco ou a sua senha sejam diferentes dos padrões, defina as variáveis no mesmo terminal antes de iniciar o servidor:

- **Linux / macOS:**
  ```bash
  export PGHOST="localhost"
  export PGPORT="5432"
  export PGDATABASE="streaming_musicas"
  export PGUSER="postgres"
  export PGPASSWORD="sua_senha"
  ```
- **Windows (PowerShell):**
  ```powershell
  $env:PGHOST="localhost"
  $env:PGPORT="5432"
  $env:PGDATABASE="streaming_musicas"
  $env:PGUSER="postgres"
  $env:PGPASSWORD="sua_senha"
  ```
- **Windows (CMD):**
  ```cmd
  set PGHOST=localhost
  set PGPORT=5432
  set PGDATABASE=streaming_musicas
  set PGUSER=postgres
  set PGPASSWORD=sua_senha
  ```

## Execução

Com o ambiente virtual ativado e as variáveis configuradas, execute:

```bash
python app.py
```

Abra o navegador e acesse:
- **URL principal:** `http://127.0.0.1:5000` (redireciona para `/consultar`)
- **Consultar Catálogo:** `http://127.0.0.1:5000/consultar`
- **Cadastrar Música:** `http://127.0.0.1:5000/inserir`

## Exemplos rápidos de uso

1. **Consulta parametrizada (`/consultar`):**
   - Busque por título `Die Lit` ou filtre por gênero musical e duração mínima (ex.: `300` segundos).
2. **Inserção e validação pelos gatilhos (`/inserir`):**
   - **Caso barrado (RN04):** vincule ao álbum `#1 - Die Lit` informando uma posição que pule a sequência atual (ex.: posição `15`). O PostgreSQL bloqueará a inserção e a tela exibirá a mensagem de erro.
   - **Caso válido (RN01, RN03, RN04, RN05):** vincule ao álbum `#1 - Die Lit` informando ano `1981` (menor ou igual ao do álbum) e a próxima posição sequencial (`total atual de faixas + 1`). A música será inserida e o contador de faixas do álbum será atualizado automaticamente pelo gatilho `RN03`.