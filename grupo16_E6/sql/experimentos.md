# Seção 8.2 — Experimentos e Análise do Plano de Execução

Sistema de Gestão de Streaming de Músicas — DCC 060 (Banco de Dados) — Grupo 16

Todos os experimentos foram executados no PostgreSQL após a carga completa (`02_carga.sql`) e execução de `ANALYZE`, garantindo estatísticas atualizadas em `pg_statistic`.

---

## Tabela Consolidada dos Experimentos

| Consulta / Experimento | Tabela principal (linhas) | Tempo sem índice | Tempo com índice | Operação antes | Operação depois |
|---|---|---|---|---|---|
| **E1:** Filtro seletivo por gênero e duração (`id_genero = 4 AND duracao = 410`) | `musica` (249.995) | 10,128 ms | 0,171 ms | Parallel Seq Scan | Bitmap Index Scan (`idx_musica_genero_duracao`) + Bitmap Heap Scan |
| **E2 (C11):** Álbuns com música > 300s (`duracao > 300`) | `musica` (249.995) | 37,120 ms | 41,649 ms | Seq Scan | Bitmap Index Scan (`idx_musica_duracao`) + Bitmap Heap Scan |
| **E3 (C18):** Últimas 10 reproduções da música 1234 | `reproducao` (200.000) | 7,718 ms | 0,035 ms | Parallel Seq Scan + Sort | Index Scan (`idx_reproducao_musica_data`) |
| **E4:** Músicas compostas pelo artista 500 | `musica_artista_composicao` (312.493) | 9,532 ms | 1,052 ms | Parallel Seq Scan | Bitmap Index Scan (`idx_musica_artista_composicao_artista`) + Bitmap Heap Scan |
| **E5 (Índice não usado):** Contagem de músicas com `duracao > 180` (~80% da tabela) | `musica` (249.995) | *[inserir]* | *[inserir]* | Seq Scan | Seq Scan (`idx_musica_duracao` ignorado) |

---

## Experimento 1 — Busca seletiva em `musica` (`idx_musica_genero_duracao`)

**Consulta:**
```sql
SELECT id_musica, nome_musica, duracao
FROM musica
WHERE id_genero = 4 AND duracao = 410;