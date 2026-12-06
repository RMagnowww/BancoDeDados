SET client_encoding = 'UTF8';

-- ================================================================
-- E6 - Índices secundários (item 8.1 do relatório)
-- Sistema de Gestão de Streaming de Músicas - DCC 060 - Grupo 16
-- ================================================================

BEGIN;

-- Índice 1: idx_musica_genero_duracao
-- Tabela: musica (249.995 linhas)
-- Colunas: (id_genero, duracao)
-- Tipo: B-tree
-- Consultas beneficiadas: Consulta 1 (busca seletiva por gênero + duração)
--   e tela de consulta parametrizada do protótipo (RF11).
CREATE INDEX idx_musica_genero_duracao
    ON musica USING btree (id_genero, duracao);

-- Índice 2: idx_musica_duracao
-- Tabela: musica (249.995 linhas)
-- Colunas: (duracao)
-- Tipo: B-tree
-- Consultas beneficiadas: Consulta 11 (filtro por duração > 300) e buscas
--   por faixa de duração no protótipo.
--   Observação (Experimento): na Consulta 11 (~40% das linhas têm duracao > 300),
--   este índice NÃO deve ser escolhido pelo otimizador, que prefere Seq Scan.
CREATE INDEX idx_musica_duracao
    ON musica USING btree (duracao);

-- Índice 3: idx_reproducao_musica_data
-- Tabela: reproducao (200.000 linhas)
-- Colunas: (id_musica, data_hora DESC)
-- Tipo: B-tree
-- Consultas beneficiadas: Consulta 18 (histórico recente de uma música)
--   e relatórios de auditoria de reprodução por faixa (RF12).
CREATE INDEX idx_reproducao_musica_data
    ON reproducao USING btree (id_musica, data_hora DESC);

-- Índice 4: idx_musica_artista_composicao_artista
-- Tabela: musica_artista_composicao (312.493 linhas)
-- Colunas: (id_artista)
-- Tipo: B-tree
-- Consultas beneficiadas: Consulta 3 e busca por compositor no protótipo
--   (a PK (id_musica, id_artista) não indexa id_artista isoladamente).
CREATE INDEX idx_musica_artista_composicao_artista
    ON musica_artista_composicao USING btree (id_artista);

COMMIT;

ANALYZE musica;
ANALYZE reproducao;
ANALYZE musica_artista_composicao;