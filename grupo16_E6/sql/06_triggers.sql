SET client_encoding = 'UTF8';

-- ================================================================
-- E6 - Gatilhos, funções e verificação (itens 7.2 e 7.3 do relatório)
-- Sistema de Gestão de Streaming de Músicas - DCC 060 - Grupo 16
-- Base: 01_esquema.sql + 02_carga.sql (PostgreSQL 14+).
--
-- Regras da Seção 2.2 implementadas por gatilho:
--   RN01: ano da música não pode ser posterior ao ano do álbum.
--   RN02: exclusão de compositor bloqueada se a música ficar sem autor.
--   RN03: atualização automática de lancamento.numero_musicas.
--   RN04: numeração das faixas no álbum sequencial e sem buracos.
--   RN05: ano de lançamento de álbum ou música não pode ser futuro.
--   RN07: atribuição automática da próxima posição na playlist.
--   RN08: recálculo contínuo das posições após remoção na playlist.
--   RN10: limite máximo de 500 faixas por playlist.
-- ================================================================

BEGIN;

-- ----------------------------------------------------------------
-- RN05 - Ano de lançamento não pode ser superior ao ano corrente
-- Por que DDL não resolve: restrições CHECK no PostgreSQL exigem
-- expressões imutáveis e são avaliadas apenas na gravação da linha;
-- depender de CURRENT_DATE exige verificação dinâmica em gatilho.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn05_ano_nao_futuro()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
DECLARE
    v_ano_atual INTEGER := EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER;
BEGIN
    IF NEW.ano_lancamento > v_ano_atual THEN
        RAISE EXCEPTION 'RN05: o ano de lançamento (%) em % não pode ser superior ao ano corrente (%).',
            NEW.ano_lancamento, TG_TABLE_NAME, v_ano_atual;
    END IF;
    RETURN NEW;
END;
$f$;

CREATE TRIGGER trg_rn05_lancamento_ano
BEFORE INSERT OR UPDATE OF ano_lancamento ON lancamento
FOR EACH ROW
EXECUTE FUNCTION fn_rn05_ano_nao_futuro();

CREATE TRIGGER trg_rn05_musica_ano
BEFORE INSERT OR UPDATE OF ano_lancamento ON musica
FOR EACH ROW
EXECUTE FUNCTION fn_rn05_ano_nao_futuro();

-- ----------------------------------------------------------------
-- RN01 - Ano da música não pode ser posterior ao ano do álbum
-- Por que DDL não resolve: CHECK só acessa colunas da mesma linha e
-- da mesma tabela; aqui comparamos musica.ano_lancamento com
-- lancamento.ano_lancamento (outra relação).
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn01_musica_ano_album()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
DECLARE
    v_ano_album INTEGER;
BEGIN
    IF NEW.id_album IS NOT NULL THEN
        SELECT l.ano_lancamento
        INTO v_ano_album
        FROM lancamento l
        WHERE l.id_lancamento = NEW.id_album;

        IF FOUND AND NEW.ano_lancamento > v_ano_album THEN
            RAISE EXCEPTION 'RN01: o ano da música (%) não pode ser posterior ao ano do álbum % (%).',
                NEW.ano_lancamento, NEW.id_album, v_ano_album;
        END IF;
    END IF;
    RETURN NEW;
END;
$f$;

CREATE TRIGGER trg_rn01_musica_ano_album
BEFORE INSERT OR UPDATE OF ano_lancamento, id_album ON musica
FOR EACH ROW
EXECUTE FUNCTION fn_rn01_musica_ano_album();

CREATE OR REPLACE FUNCTION fn_rn01_lancamento_ano_album()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM musica m
        WHERE m.id_album = NEW.id_lancamento
          AND m.ano_lancamento > NEW.ano_lancamento
    ) THEN
        RAISE EXCEPTION 'RN01: o álbum % já possui música com ano de lançamento posterior a %.',
            NEW.id_lancamento, NEW.ano_lancamento;
    END IF;
    RETURN NEW;
END;
$f$;

CREATE TRIGGER trg_rn01_lancamento_ano_album
BEFORE UPDATE OF ano_lancamento ON lancamento
FOR EACH ROW
EXECUTE FUNCTION fn_rn01_lancamento_ano_album();

-- ----------------------------------------------------------------
-- RN02 - Não deixar música sem nenhum compositor registrado
-- Por que DDL não resolve: chaves estrangeiras impedem exclusão de
-- artista com créditos, mas não impedem remover a última linha de
-- autoria em musica_artista_composicao condicionado a outras linhas.
-- Nota: se a própria música estiver sendo excluída (ON DELETE CASCADE),
-- a linha em musica já não existe e a remoção em cascata é permitida.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn02_compositor_minimo()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.id_musica = OLD.id_musica THEN
        RETURN NEW;
    END IF;

    IF EXISTS (SELECT 1 FROM musica m WHERE m.id_musica = OLD.id_musica) THEN
        IF NOT EXISTS (
            SELECT 1
            FROM musica_artista_composicao mac
            WHERE mac.id_musica = OLD.id_musica
              AND mac.id_artista <> OLD.id_artista
        ) THEN
            RAISE EXCEPTION 'RN02: não é permitido remover o único compositor (artista %) da música %.',
                OLD.id_artista, OLD.id_musica;
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$f$;

CREATE TRIGGER trg_rn02_compositor_minimo
BEFORE DELETE OR UPDATE OF id_musica, id_artista ON musica_artista_composicao
FOR EACH ROW
EXECUTE FUNCTION fn_rn02_compositor_minimo();

-- ----------------------------------------------------------------
-- RN03 - Atualização automática de lancamento.numero_musicas
-- Por que DDL não resolve: restrições declarativas não mantêm
-- atributos derivados calculados a partir de outras tabelas quando
-- linhas são inseridas, alteradas ou excluídas.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn03_atualizar_numero_musicas_musica()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
BEGIN
    IF TG_OP IN ('DELETE', 'UPDATE')
       AND OLD.id_album IS NOT NULL
       AND (TG_OP = 'DELETE' OR OLD.id_album IS DISTINCT FROM NEW.id_album) THEN
        UPDATE lancamento
        SET numero_musicas = (SELECT COUNT(*) FROM musica WHERE id_album = OLD.id_album)
        WHERE id_lancamento = OLD.id_album;
    END IF;

    IF TG_OP IN ('INSERT', 'UPDATE')
       AND NEW.id_album IS NOT NULL
       AND (TG_OP = 'INSERT' OR OLD.id_album IS DISTINCT FROM NEW.id_album) THEN
        UPDATE lancamento
        SET numero_musicas = (SELECT COUNT(*) FROM musica WHERE id_album = NEW.id_album)
        WHERE id_lancamento = NEW.id_album;
    END IF;

    RETURN NULL;
END;
$f$;

CREATE TRIGGER trg_rn03_musica_numero_musicas
AFTER INSERT OR UPDATE OF id_album OR DELETE ON musica
FOR EACH ROW
EXECUTE FUNCTION fn_rn03_atualizar_numero_musicas_musica();

CREATE OR REPLACE FUNCTION fn_rn03_atualizar_numero_musicas_single()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
BEGIN
    IF TG_OP IN ('DELETE', 'UPDATE')
       AND OLD.id_single IS NOT NULL
       AND (TG_OP = 'DELETE' OR OLD.id_single IS DISTINCT FROM NEW.id_single) THEN
        UPDATE lancamento
        SET numero_musicas = (SELECT COUNT(*) FROM single WHERE id_single = OLD.id_single)
        WHERE id_lancamento = OLD.id_single;
    END IF;

    IF TG_OP IN ('INSERT', 'UPDATE')
       AND NEW.id_single IS NOT NULL
       AND (TG_OP = 'INSERT' OR OLD.id_single IS DISTINCT FROM NEW.id_single) THEN
        UPDATE lancamento
        SET numero_musicas = (SELECT COUNT(*) FROM single WHERE id_single = NEW.id_single)
        WHERE id_lancamento = NEW.id_single;
    END IF;

    RETURN NULL;
END;
$f$;

CREATE TRIGGER trg_rn03_single_numero_musicas
AFTER INSERT OR UPDATE OF id_single OR DELETE ON single
FOR EACH ROW
EXECUTE FUNCTION fn_rn03_atualizar_numero_musicas_single();

-- ----------------------------------------------------------------
-- RN04 - Numeração sequencial sem buracos no álbum
-- Por que DDL não resolve: UNIQUE garante unicidade e CHECK garante
-- posicao_album > 0, mas nenhuma restrição declarativa impede que
-- uma inserção salte posições (ex.: 1 para 3) ou uma remoção deixe
-- lacuna intermediária. Como todas as posições são inteiros >= 1 e
-- únicas por álbum, COUNT(*) = MAX(posicao_album) garante 1..N sem buracos.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn04_sequencia_album()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
DECLARE
    v_qtd INTEGER;
    v_max INTEGER;
BEGIN
    IF TG_OP IN ('DELETE', 'UPDATE') AND OLD.id_album IS NOT NULL THEN
        SELECT COUNT(*), COALESCE(MAX(posicao_album), 0)
        INTO v_qtd, v_max
        FROM musica
        WHERE id_album = OLD.id_album;

        IF v_qtd <> v_max THEN
            RAISE EXCEPTION 'RN04: a operação deixou buraco na numeração do álbum % (faixas: %, maior posição: %).',
                OLD.id_album, v_qtd, v_max;
        END IF;
    END IF;

    IF TG_OP IN ('INSERT', 'UPDATE') AND NEW.id_album IS NOT NULL THEN
        SELECT COUNT(*), COALESCE(MAX(posicao_album), 0)
        INTO v_qtd, v_max
        FROM musica
        WHERE id_album = NEW.id_album;

        IF v_qtd <> v_max THEN
            RAISE EXCEPTION 'RN04: a numeração das faixas do álbum % deve ser sequencial a partir de 1, sem buracos (faixas: %, maior posição: %).',
                NEW.id_album, v_qtd, v_max;
        END IF;
    END IF;

    RETURN NULL;
END;
$f$;

CREATE CONSTRAINT TRIGGER trg_rn04_musica_sequencia_album
AFTER INSERT OR UPDATE OF id_album, posicao_album OR DELETE ON musica
DEFERRABLE INITIALLY IMMEDIATE
FOR EACH ROW
EXECUTE FUNCTION fn_rn04_sequencia_album();

-- ----------------------------------------------------------------
-- RN10 - Limite máximo de 500 faixas por playlist
-- Por que DDL não resolve: CHECK só inspeciona a linha atual e não
-- pode contar quantas linhas existem na tabela para aquele id_playlist.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn10_limite_playlist()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
DECLARE
    v_qtd INTEGER;
BEGIN
    IF TG_OP = 'INSERT' OR NEW.id_playlist IS DISTINCT FROM OLD.id_playlist THEN
        SELECT COUNT(*)
        INTO v_qtd
        FROM playlist_musica
        WHERE id_playlist = NEW.id_playlist;

        IF v_qtd >= 500 THEN
            RAISE EXCEPTION 'RN10: a playlist % já atingiu o limite máximo de 500 faixas.',
                NEW.id_playlist;
        END IF;
    END IF;
    RETURN NEW;
END;
$f$;

CREATE TRIGGER trg_01_rn10_playlist_limite
BEFORE INSERT OR UPDATE OF id_playlist ON playlist_musica
FOR EACH ROW
EXECUTE FUNCTION fn_rn10_limite_playlist();

-- ----------------------------------------------------------------
-- RN07 - Atribuição automática da próxima posição na playlist
-- Por que DDL não resolve: DEFAULT não aceita subconsulta dependente
-- do id_playlist inserido, nem garante sequência contínua por grupo.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn07_proxima_posicao_playlist()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
BEGIN
    SELECT COALESCE(MAX(posicao), 0) + 1
    INTO NEW.posicao
    FROM playlist_musica
    WHERE id_playlist = NEW.id_playlist;

    RETURN NEW;
END;
$f$;

CREATE TRIGGER trg_02_rn07_playlist_proxima_posicao
BEFORE INSERT ON playlist_musica
FOR EACH ROW
EXECUTE FUNCTION fn_rn07_proxima_posicao_playlist();

-- ----------------------------------------------------------------
-- RN08 - Recálculo das posições após remoção na playlist
-- Por que DDL não resolve: restrições declarativas não executam
-- UPDATE em cascata sobre as faixas subsequentes após um DELETE.
-- Usa uq_playlist_musica_posicao DEFERRABLE para renumerar sem colisão.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rn08_recalcular_posicao_playlist()
RETURNS TRIGGER
LANGUAGE plpgsql AS $f$
DECLARE
    v_id_playlist INTEGER;
BEGIN
    SET CONSTRAINTS uq_playlist_musica_posicao DEFERRED;

    FOR v_id_playlist IN
        SELECT DISTINCT id_playlist FROM removidas
    LOOP
        WITH reordenado AS (
            SELECT id_playlist,
                   id_musica,
                   ROW_NUMBER() OVER (ORDER BY posicao) AS nova_posicao
            FROM playlist_musica
            WHERE id_playlist = v_id_playlist
        )
        UPDATE playlist_musica pm
        SET posicao = r.nova_posicao
        FROM reordenado r
        WHERE pm.id_playlist = r.id_playlist
          AND pm.id_musica = r.id_musica
          AND pm.posicao <> r.nova_posicao;
    END LOOP;

    SET CONSTRAINTS uq_playlist_musica_posicao IMMEDIATE;
    RETURN NULL;
END;
$f$;

CREATE TRIGGER trg_rn08_playlist_recalcular_posicao
AFTER DELETE ON playlist_musica
REFERENCING OLD TABLE AS removidas
FOR EACH STATEMENT
EXECUTE FUNCTION fn_rn08_recalcular_posicao_playlist();

COMMIT;

-- ================================================================
-- Item 7.3 - Verificação dos gatilhos (tudo desfeito no ROLLBACK)
-- ================================================================

BEGIN;

CREATE FUNCTION pg_temp.deve_falhar(p_sql TEXT, p_prefixo TEXT DEFAULT NULL)
RETURNS TEXT
LANGUAGE plpgsql AS $f$
DECLARE
    v_estado TEXT;
    v_msg    TEXT;
BEGIN
    BEGIN
        EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_estado = RETURNED_SQLSTATE,
                                v_msg    = MESSAGE_TEXT;
        IF p_prefixo IS NOT NULL AND v_msg NOT LIKE p_prefixo || '%' THEN
            RAISE EXCEPTION 'erro inesperado (%): %', v_estado, v_msg;
        END IF;
        RETURN 'ERROR (' || v_estado || '): ' || v_msg;
    END;
    RAISE EXCEPTION 'o comando deveria ter sido rejeitado: %', p_sql;
END;
$f$;

-- ----------------------------------------------------------------
-- RN05: bloqueio de ano futuro (barrado) e ano corrente (aceito)
-- ----------------------------------------------------------------
-- Esperado: BARRADO por RN05.
SELECT pg_temp.deve_falhar($$
    INSERT INTO lancamento (id_lancamento, nome_lancamento, ano_lancamento, id_genero)
    VALUES (900201, 'Álbum Futuro', EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER + 1, 1)
$$, 'RN05');

-- Esperado: BARRADO por RN05 (música futura).
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero)
    VALUES (900201, 'Faixa Futura', 200, EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER + 1, 1)
$$, 'RN05');

-- Esperado: ACEITO (ano corrente).
INSERT INTO lancamento (id_lancamento, nome_lancamento, ano_lancamento, id_genero)
VALUES (900202, 'Álbum Atual', EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER, 1);

-- ----------------------------------------------------------------
-- RN01: música com ano posterior ao do álbum (barrado) e igual/anterior (aceito)
-- Álbum 1 ("Die Lit") é de 1981 e tem 9 faixas (posições 1..9).
-- ----------------------------------------------------------------
-- Esperado: BARRADO por RN01.
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
    VALUES (900203, 'Faixa Pós-Álbum', 190, 2020, 2, 1, 10)
$$, 'RN01');

-- Esperado: BARRADO por RN01 (tentativa de recuar o ano do álbum 1 para 1980, abaixo das faixas de 1981).
SELECT pg_temp.deve_falhar($$
    UPDATE lancamento SET ano_lancamento = 1980 WHERE id_lancamento = 1
$$, 'RN01');

-- ----------------------------------------------------------------
-- RN04 e RN03: numeração com buraco (barrado), sequência válida (aceito) e contagem automática
-- ----------------------------------------------------------------
-- Esperado: BARRADO por RN04 (pular da posição 9 para a 12 no álbum 1).
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
    VALUES (900204, 'Faixa Saltada', 190, 1981, 2, 1, 12)
$$, 'RN04');

-- Esperado: BARRADO por RN04 (remover faixa intermediária 2 do álbum 1 deixaria buraco).
SELECT pg_temp.deve_falhar($$
    DELETE FROM musica WHERE id_musica = 2
$$, 'RN04');

-- Esperado: ACEITO (posição 10, ano 1981 <= 1981); RN03 atualiza numero_musicas do álbum 1 de 9 para 10.
SELECT numero_musicas AS antes_insercao FROM lancamento WHERE id_lancamento = 1;
INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
VALUES (900205, 'Faixa 10 Válida', 210, 1981, 2, 1, 10);
SELECT numero_musicas AS depois_insercao FROM lancamento WHERE id_lancamento = 1;

-- Esperado: ACEITO (remoção da última faixa, posição 10); RN03 volta numero_musicas para 9.
DELETE FROM musica WHERE id_musica = 900205;
SELECT numero_musicas AS depois_remocao FROM lancamento WHERE id_lancamento = 1;

-- ----------------------------------------------------------------
-- RN02: remover único compositor (barrado) vs remover um coautor (aceito)
-- Música 1 tem 1 compositor (108); música 4 tem 2 compositores (129 e 140).
-- ----------------------------------------------------------------
-- Esperado: BARRADO por RN02.
SELECT pg_temp.deve_falhar($$
    DELETE FROM musica_artista_composicao WHERE id_musica = 1 AND id_artista = 108
$$, 'RN02');

-- Esperado: ACEITO (música 4 mantém o coautor 140).
DELETE FROM musica_artista_composicao WHERE id_musica = 4 AND id_artista = 129;
SELECT id_musica, id_artista AS coautor_restante FROM musica_artista_composicao WHERE id_musica = 4;

-- ----------------------------------------------------------------
-- RN07 e RN08: posição automática na playlist e recálculo após remoção
-- Playlist 1 possui inicialmente 6 faixas (posições 1..6) e não contém a música 1.
-- ----------------------------------------------------------------
-- Esperado: ACEITO; RN07 atribui posicao = 7 automaticamente.
INSERT INTO playlist_musica (id_playlist, id_musica) VALUES (1, 1);
SELECT id_musica, posicao FROM playlist_musica WHERE id_playlist = 1 ORDER BY posicao;

-- Esperado: ACEITO; remoção da faixa na posição 2 faz RN08 renumerar 1..6 sem buracos.
DELETE FROM playlist_musica WHERE id_playlist = 1 AND posicao = 2;
SELECT id_musica, posicao FROM playlist_musica WHERE id_playlist = 1 ORDER BY posicao;

-- ----------------------------------------------------------------
-- RN10: limite máximo de 500 faixas por playlist
-- ----------------------------------------------------------------
INSERT INTO playlist (id_playlist, nome_playlist, visibilidade, id_criador)
VALUES (900200, 'Playlist Teste 500', 'Pública', 3101);

-- Esperado: ACEITO (500 faixas).
INSERT INTO playlist_musica (id_playlist, id_musica)
SELECT 900200, g FROM generate_series(1, 500) AS g;
SELECT count(*) AS total_na_playlist, max(posicao) AS ultima_posicao
FROM playlist_musica WHERE id_playlist = 900200;

-- Esperado: BARRADO por RN10 (501ª faixa).
SELECT pg_temp.deve_falhar($$
    INSERT INTO playlist_musica (id_playlist, id_musica) VALUES (900200, 501)
$$, 'RN10');

ROLLBACK;