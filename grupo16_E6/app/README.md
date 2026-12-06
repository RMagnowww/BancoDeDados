# Protótipo Web — Gestão de Streaming de Músicas (Grupo 16)

Aplicação web em **Python + Flask + psycopg2** conectada ao PostgreSQL, com duas telas:
1. **Consultar Catálogo (`/consultar`):** busca parametrizada por título (música ou álbum), artista/compositor, gênero e duração mínima (RF11).
2. **Cadastrar Música (`/inserir`):** inserção transacional de música com artista principal e compositor, acionando os gatilhos RN01, RN03, RN04 e RN05 (RF04, RF05, RF06, RF07).

## Pré-requisitos
- Python 3.10+
- PostgreSQL 14+ com os scripts `01_esquema.sql` até `07_indices.sql` executados em ordem.

## Instalação e execução
```bash
cd app
python -m venv .venv
# Linux/macOS: source .venv/bin/activate
# Windows: .venv\Scripts\activate
pip install -r requirements.txt