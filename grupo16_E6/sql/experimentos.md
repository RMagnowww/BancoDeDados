# Seção 8.2 — Experimentos e Leitura do Plano de Execução

Sistema de Gestão de Streaming de Músicas — DCC 060 (Banco de Dados) — Grupo 16

Todos os experimentos foram executados no **PostgreSQL 16.15** após a carga completa (`02_carga.sql`) e execução de `ANALYZE`, garantindo estatísticas atualizadas em `pg_statistic`.

---

## Tabela Consolidada dos Experimentos

| Experimento | Tabela principal (linhas) | Custo antes | Custo depois | Tempo sem índice | Tempo com índice | Operação antes | Operação depois |
|---|---|---|---|---|---|---|---|
| **E1:** `musica` (`id_genero = 4 AND duracao = 410`) | `musica` (249.995) | 1000.00..5537.74 | 4.72..153.01 | 8,831 ms | 0,113 ms | Parallel Seq Scan | Bitmap Index Scan (`idx_musica_genero_duracao`) + Bitmap Heap Scan |
| **E2 (C11):** `musica` (`duracao > 300`) | `musica` (249.995) | 6136.39..7038.08 | 5418.27..6320.79 | 41,555 ms | 37,653 ms | Seq Scan | Bitmap Index Scan (`idx_musica_duracao`) + Bitmap Heap Scan |
| **E3:** `reproducao` (`id_musica = 2 ORDER BY data_hora DESC LIMIT 10`) | `reproducao` (200.000) | 3745.61..3745.73 | 0.42..8.44 | 7,296 ms | 0,021 ms | Parallel Seq Scan + Sort | Index Scan (`idx_reproducao_musica_data`) |
| **E4:** Composição do artista 500 | `musica_artista_composicao` (312.493) | 1000.42..5743.67 | 5.62..1129.13 | 8,589 ms | 0,908 ms | Parallel Seq Scan | Bitmap Index Scan (`idx_musica_artista_composicao_artista`) + Bitmap Heap Scan |
| **E5 (Índice não usado):** `musica` (`duracao > 180`) | `musica` (249.995) | 0.00..5452.94 | 0.00..5452.94 | 25,511 ms | 28,177 ms | Seq Scan | Seq Scan (`idx_musica_duracao` não usado) |

---

## Experimento 1 — Busca seletiva em `musica` (`idx_musica_genero_duracao`)

**Consulta:**
```sql
SELECT id_musica, nome_musica FROM musica WHERE id_genero = 4 AND duracao = 410;
```

### Saída `EXPLAIN ANALYZE` ANTES do índice
```text
 Gather  (cost=1000.00..5537.74 rows=39 width=24) (actual time=0.205..8.800 rows=23 loops=1)
   Workers Planned: 1
   Workers Launched: 1
   Buffers: shared hit=2328
   ->  Parallel Seq Scan on musica  (cost=0.00..4533.84 rows=23 width=24) (actual time=0.425..6.427 rows=12 loops=2)
         Filter: ((id_genero = 4) AND (duracao = 410))
         Rows Removed by Filter: 124986
         Buffers: shared hit=2328
 Planning:
   Buffers: shared hit=84
 Planning Time: 0.189 ms
 Execution Time: 8.831 ms
```

### Saída `EXPLAIN ANALYZE` DEPOIS do índice
```text
 Bitmap Heap Scan on musica  (cost=4.72..153.01 rows=41 width=24) (actual time=0.014..0.081 rows=23 loops=1)
   Recheck Cond: ((id_genero = 4) AND (duracao = 410))
   Heap Blocks: exact=23
   Buffers: shared hit=25
   ->  Bitmap Index Scan on idx_musica_genero_duracao  (cost=0.00..4.71 rows=41 width=0) (actual time=0.007..0.007 rows=23 loops=1)
         Index Cond: ((id_genero = 4) AND (duracao = 410))
         Buffers: shared hit=2
 Planning:
   Buffers: shared hit=115
 Planning Time: 0.241 ms
 Execution Time: 0.113 ms
```

**Análise:**
- **Operação que mudou:** de `Parallel Seq Scan` (varrendo todos os 2.328 blocos e descartando 124.986 linhas por worker) para `Bitmap Index Scan` em `idx_musica_genero_duracao` seguido de `Bitmap Heap Scan` sobre apenas **23 blocos** da tabela (25 buffers no total).
- **Custo estimado vs. tempo real:** o custo total estimado caiu de **5537.74** para **153.01** (redução de ~36x), acompanhado pela queda do tempo real de **8,831 ms** para **0,113 ms** (~78x mais rápido). A seletividade extrema (23 linhas de 249.995 ≈ 0,009%) torna o índice altamente vantajoso.

---

## Experimento 2 — Consulta 11: filtro de seletividade média (`idx_musica_duracao`)

**Consulta (Consulta 11):**
```sql
SELECT l.nome_lancamento
FROM lancamento l
WHERE l.id_lancamento IN (
    SELECT m.id_album
    FROM musica m
    WHERE m.duracao > 300
);
```

### Saída `EXPLAIN ANALYZE` ANTES do índice
```text
 Hash Join  (cost=6136.39..7038.08 rows=19477 width=23) (actual time=34.714..40.563 rows=20000 loops=1)
   Hash Cond: (l.id_lancamento = m.id_album)
   Buffers: shared hit=2609
   ->  Seq Scan on lancamento l  (cost=0.00..601.00 rows=32000 width=27) (actual time=0.003..1.808 rows=32000 loops=1)
         Buffers: shared hit=281
   ->  Hash  (cost=5893.33..5893.33 rows=19445 width=4) (actual time=34.622..34.623 rows=20000 loops=1)
         Buckets: 32768  Batches: 1  Memory Usage: 960kB
         Buffers: shared hit=2328
         ->  HashAggregate  (cost=5698.88..5893.33 rows=19445 width=4) (actual time=30.626..32.588 rows=20001 loops=1)
               Group Key: m.id_album
               Batches: 1  Memory Usage: 1809kB
               Buffers: shared hit=2328
               ->  Seq Scan on musica m  (cost=0.00..5452.94 rows=98378 width=4) (actual time=0.004..19.540 rows=99165 loops=1)
                     Filter: (duracao > 300)
                     Rows Removed by Filter: 150830
                     Buffers: shared hit=2328
 Planning Time: 0.327 ms
 Execution Time: 41.555 ms
```

### Saída `EXPLAIN ANALYZE` DEPOIS do índice
```text
 Hash Join  (cost=5418.27..6320.79 rows=19552 width=23) (actual time=29.826..36.581 rows=20000 loops=1)
   Hash Cond: (l.id_lancamento = m.id_album)
   Buffers: shared hit=2700
   ->  Seq Scan on lancamento l  (cost=0.00..601.00 rows=32000 width=27) (actual time=0.003..1.871 rows=32000 loops=1)
         Buffers: shared hit=281
   ->  Hash  (cost=5174.22..5174.22 rows=19524 width=4) (actual time=29.736..29.737 rows=20000 loops=1)
         Buckets: 32768  Batches: 1  Memory Usage: 960kB
         Buffers: shared hit=2419
         ->  HashAggregate  (cost=4978.98..5174.22 rows=19524 width=4) (actual time=25.866..27.736 rows=20001 loops=1)
               Group Key: m.id_album
               Batches: 1  Memory Usage: 1809kB
               Buffers: shared hit=2419
               ->  Bitmap Heap Scan on musica m  (cost=1145.91..4728.14 rows=100338 width=4) (actual time=2.986..15.280 rows=99165 loops=1)
                     Recheck Cond: (duracao > 300)
                     Heap Blocks: exact=2328
                     Buffers: shared hit=2419
                     ->  Bitmap Index Scan on idx_musica_duracao  (cost=0.00..1120.83 rows=100338 width=0) (actual time=2.733..2.734 rows=99165 loops=1)
                           Index Cond: (duracao > 300)
                           Buffers: shared hit=91
 Planning Time: 0.275 ms
 Execution Time: 37.653 ms
```

**Análise:**
- **Operação que mudou:** a leitura em `musica` passou de `Seq Scan` para `Bitmap Index Scan` (`idx_musica_duracao`) + `Bitmap Heap Scan`.
- **Custo estimado vs. tempo real:** o custo estimado do nó em `musica` caiu apenas ~13% (**5452.94** para **4728.14**) e o custo total da consulta de **7038.08** para **6320.79**, refletindo em uma variação marginal no tempo real (**41,555 ms** para **37,653 ms**). Como 99.165 linhas (~39,7% da tabela) estão espalhadas por todos os **2.328 blocos** do heap (`Heap Blocks: exact=2328`), o `Bitmap Heap Scan` ainda lê todos os blocos da tabela somados a 91 páginas do índice (`2.700` buffers vs. `2.609` antes).

---

## Experimento 3 — Histórico de reprodução ordenado (`idx_reproducao_musica_data`)

**Consulta (núcleo sobre `reproducao` da Consulta 18):**
```sql
SELECT * FROM reproducao WHERE id_musica = 2 ORDER BY data_hora DESC LIMIT 10;
```

### Saída `EXPLAIN ANALYZE` ANTES do índice
```text
 Limit  (cost=3745.61..3745.73 rows=1 width=24) (actual time=5.875..7.280 rows=1 loops=1)
   Buffers: shared hit=1331
   ->  Gather Merge  (cost=3745.61..3745.73 rows=1 width=24) (actual time=5.874..7.278 rows=1 loops=1)
         Workers Planned: 1
         Workers Launched: 1
         Buffers: shared hit=1331
         ->  Sort  (cost=2745.60..2745.60 rows=1 width=24) (actual time=4.872..4.872 rows=0 loops=2)
               Sort Key: data_hora DESC
               Sort Method: quicksort  Memory: 25kB
               Buffers: shared hit=1331
               Worker 0:  Sort Method: quicksort  Memory: 25kB
               ->  Parallel Seq Scan on reproducao  (cost=0.00..2745.59 rows=1 width=24) (actual time=3.568..4.842 rows=0 loops=2)
                     Filter: (id_musica = 2)
                     Rows Removed by Filter: 100000
                     Buffers: shared hit=1275
 Planning Time: 0.132 ms
 Execution Time: 7.296 ms
```

### Saída `EXPLAIN ANALYZE` DEPOIS do índice
```text
 Limit  (cost=0.42..8.44 rows=1 width=24) (actual time=0.013..0.014 rows=1 loops=1)
   Buffers: shared hit=4
   ->  Index Scan using idx_reproducao_musica_data on reproducao  (cost=0.42..8.44 rows=1 width=24) (actual time=0.013..0.013 rows=1 loops=1)
         Index Cond: (id_musica = 2)
         Buffers: shared hit=4
 Planning Time: 0.145 ms
 Execution Time: 0.021 ms
```

**Análise:**
- **Operação que mudou:** eliminou a combinação `Parallel Seq Scan` + `Sort` + `Gather Merge`, substituindo-a por um único `Index Scan` sobre `idx_reproducao_musica_data`. Como o índice já é ordenado por `(id_musica, data_hora DESC)`, não há ordenação em memória.
- **Custo estimado vs. tempo real:** o custo estimado despencou de **3745.73** para **8.44** (~444x menor), e os buffers lidos caíram de **1.331** para **4**, reduzindo o tempo real de **7,296 ms** para **0,021 ms** (~347x mais rápido).

---

## Experimento 4 — Busca por compositor (`idx_musica_artista_composicao_artista`)

**Consulta:**
```sql
SELECT m.id_musica, m.nome_musica
FROM musica_artista_composicao mac
INNER JOIN musica m ON m.id_musica = mac.id_musica
WHERE mac.id_artista = 500;
```

### Saída `EXPLAIN ANALYZE` ANTES do índice
```text
 Gather  (cost=1000.42..5743.67 rows=229 width=20) (actual time=0.115..8.567 rows=168 loops=1)
   Workers Planned: 1
   Workers Launched: 1
   Buffers: shared hit=2056
   ->  Nested Loop  (cost=0.42..4720.77 rows=135 width=20) (actual time=0.074..6.212 rows=84 loops=2)
         Buffers: shared hit=2056
         ->  Parallel Seq Scan on musica_artista_composicao mac  (cost=0.00..3680.74 rows=135 width=4) (actual time=0.062..5.859 rows=84 loops=2)
               Filter: (id_artista = 500)
               Rows Removed by Filter: 156162
               Buffers: shared hit=1383
         ->  Index Scan using pk_musica on musica m  (cost=0.42..7.70 rows=1 width=24) (actual time=0.004..0.004 rows=1 loops=168)
               Index Cond: (id_musica = mac.id_musica)
               Buffers: shared hit=673
 Planning Time: 0.215 ms
 Execution Time: 8.589 ms
```

### Saída `EXPLAIN ANALYZE` DEPOIS do índice
```text
 Nested Loop  (cost=5.62..1129.13 rows=100 width=20) (actual time=0.032..0.889 rows=168 loops=1)
   Buffers: shared hit=843
   ->  Bitmap Heap Scan on musica_artista_composicao mac  (cost=5.20..317.38 rows=100 width=4) (actual time=0.028..0.411 rows=168 loops=1)
         Recheck Cond: (id_artista = 500)
         Heap Blocks: exact=168
         Buffers: shared hit=171
         ->  Bitmap Index Scan on idx_musica_artista_composicao_artista  (cost=0.00..5.17 rows=100 width=0) (actual time=0.010..0.010 rows=168 loops=1)
               Index Cond: (id_artista = 500)
               Buffers: shared hit=3
   ->  Index Scan using pk_musica on musica m  (cost=0.42..8.12 rows=1 width=24) (actual time=0.003..0.003 rows=1 loops=168)
         Index Cond: (id_musica = mac.id_musica)
         Buffers: shared hit=672
 Planning Time: 0.207 ms
 Execution Time: 0.908 ms
```

**Análise:**
- **Operação que mudou:** a tabela `musica_artista_composicao` (312.493 linhas) tem chave primária `(id_musica, id_artista)`, que não indexa consultas filtradas apenas por `id_artista`. Com `idx_musica_artista_composicao_artista`, o acesso externo no `Nested Loop` mudou de `Parallel Seq Scan` (1.383 buffers) para `Bitmap Index Scan` + `Bitmap Heap Scan` (171 buffers).
- **Custo estimado vs. tempo real:** o custo estimado total caiu de **5743.67** para **1129.13**, e o tempo real baixou de **8,589 ms** para **0,908 ms** (~9,5x mais rápido).

---

## Experimento 5 — Caso em que o índice criado NÃO é usado (`idx_musica_duracao`)

**Consulta:**
```sql
SELECT id_musica, nome_musica FROM musica WHERE duracao > 180;
```

### Plano escolhido pelo otimizador (MESMO após `07_indices.sql`)
```text
 Seq Scan on musica  (cost=0.00..5452.94 rows=200173 width=24) (actual time=0.005..19.929 rows=199164 loops=1)
   Filter: (duracao > 180)
   Rows Removed by Filter: 50831
   Buffers: shared hit=2328
 Planning Time: 0.032 ms
 Execution Time: 28.177 ms
```

### Comparação com os planos forçados (para validação de custo)
- **Com `enable_seqscan = off, enable_indexscan = off` (forçando Bitmap):**
```text
 Bitmap Heap Scan on musica  (cost=2279.64..7109.80 rows=200173 width=24) (actual time=5.456..22.874 rows=199164 loops=1)
   Recheck Cond: (duracao > 180)
   Heap Blocks: exact=2328
   Buffers: shared hit=2509
   ->  Bitmap Index Scan on idx_musica_duracao  (cost=0.00..2229.59 rows=200173 width=0) (actual time=5.195..5.196 rows=199164 loops=1)
         Index Cond: (duracao > 180)
         Buffers: shared hit=181
 Execution Time: 30.099 ms
```
- **Com `enable_seqscan = off, enable_bitmapscan = off` (forçando Index Scan):**
```text
 Index Scan using idx_musica_duracao on musica  (cost=0.29..13543.30 rows=200173 width=24) (actual time=0.009..59.594 rows=199164 loops=1)
   Index Cond: (duracao > 180)
   Buffers: shared hit=199344
 Execution Time: 66.858 ms
```

**Explicação:**
O predicado `duracao > 180` seleciona **199.164 de 249.995 linhas (~79,7% da tabela)**. Pelas estatísticas de histograma em `pg_statistic`, o otimizador estima retornar 200.173 tuplas e calcula os três custos:
1. `Seq Scan`: custo **5452.94** (2.328 buffers sequenciais, **28,177 ms** reais);
2. `Bitmap Heap Scan` via `idx_musica_duracao`: custo **7109.80** (2.509 buffers, pois lê os mesmos 2.328 blocos do heap mais 181 páginas do índice, **30,099 ms** reais);
3. `Index Scan` via `idx_musica_duracao`: custo **13543.30** (199.344 acessos a buffers visitando ponteiros linha a linha, **66,858 ms** reais).

Como o custo estimado da varredura sequencial (`5452.94`) é menor que ambas as alternativas com índice, o PostgreSQL **ignora intencionalmente `idx_musica_duracao`** e mantém o `Seq Scan`, decisão confirmada pelos tempos reais medidos.