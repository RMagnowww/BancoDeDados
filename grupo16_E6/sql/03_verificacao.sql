SET client_encoding = 'UTF8';

BEGIN;

CREATE FUNCTION pg_temp.deve_falhar(p_sql TEXT, p_sqlstate TEXT, p_restricao TEXT DEFAULT NULL)
RETURNS TEXT
LANGUAGE plpgsql AS $f$
DECLARE
    v_estado    TEXT;
    v_msg       TEXT;
    v_detalhe   TEXT;
    v_restricao TEXT;
BEGIN
    BEGIN
        EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_estado    = RETURNED_SQLSTATE,
                                v_msg       = MESSAGE_TEXT,
                                v_detalhe   = PG_EXCEPTION_DETAIL,
                                v_restricao = CONSTRAINT_NAME;
        IF v_estado <> p_sqlstate OR (p_restricao IS NOT NULL AND v_restricao IS DISTINCT FROM p_restricao) THEN
            RAISE EXCEPTION 'erro inesperado (%): %', v_estado, v_msg;
        END IF;
        RETURN 'ERROR: ' || v_msg || coalesce(' DETAIL: ' || v_detalhe, '');
    END;
    RAISE EXCEPTION 'o comando deveria ter sido rejeitado: %', p_sql;
END;
$f$;

-- RN04: segunda faixa na posição 1 do álbum 1.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_musica_album_posicao"
-- DETAIL:  Key (id_album, posicao_album)=(1, 1) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
    VALUES (900010, 'Faixa repetida', 200, 2020, 1, 1, 1) $$, '23505', 'uq_musica_album_posicao');

-- RN06: a música 1109 já está na playlist 1.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "pk_playlist_musica"
-- DETAIL:  Key (id_playlist, id_musica)=(1, 1109) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO playlist_musica (id_playlist, id_musica, posicao) VALUES (1, 1109, 999) $$,
    '23505', 'pk_playlist_musica');

-- RN11: duração da música igual a zero.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "musica" violates check constraint "ck_musica_duracao"
-- DETAIL:  Failing row contains (900010, Faixa inválida, 0, 2020, 1, null, null).
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero)
    VALUES (900010, 'Faixa inválida', 0, 2020, 1) $$, '23514', 'ck_musica_duracao');

-- RN11: duração de uma música existente alterada para valor negativo.
-- Esperado: UPDATE rejeitado, a música mantém a duração original.
-- ERROR:  new row for relation "musica" violates check constraint "ck_musica_duracao"
-- DETAIL:  Failing row contains (1, Maré Distante, -45, 1981, 2, 1, 1).
SELECT pg_temp.deve_falhar($$
    UPDATE musica SET duracao = -45 WHERE id_musica = 1 $$, '23514', 'ck_musica_duracao');

-- RN11: lançamento com ano anterior a 1900.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "lancamento" violates check constraint "ck_lancamento_ano"
-- DETAIL:  Failing row contains (900010, Lançamento antigo, 1850, 0, 1).
SELECT pg_temp.deve_falhar($$
    INSERT INTO lancamento (id_lancamento, nome_lancamento, ano_lancamento, id_genero)
    VALUES (900010, 'Lançamento antigo', 1850, 1) $$, '23514', 'ck_lancamento_ano');

-- RN11: música com ano anterior a 1900.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "musica" violates check constraint "ck_musica_ano"
-- DETAIL:  Failing row contains (900010, Faixa antiga, 200, 1850, 1, null, null).
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero)
    VALUES (900010, 'Faixa antiga', 200, 1850, 1) $$, '23514', 'ck_musica_ano');

-- RN11: data de nascimento anterior a 1900.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "usuario" violates check constraint "ck_usuario_nascimento"
-- DETAIL:  Failing row contains (900010, Nascimento Antigo, 88888888801, 1850-01-01).
SELECT pg_temp.deve_falhar($$
    INSERT INTO usuario (id_usuario, nome, documento, data_nascimento)
    VALUES (900010, 'Nascimento Antigo', '88888888801', DATE '1850-01-01') $$, '23514', 'ck_usuario_nascimento');

-- RN11: número de músicas negativo.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "lancamento" violates check constraint "ck_lancamento_numero_musicas"
-- DETAIL:  Failing row contains (900010, Negativo, 2020, -1, 1).
SELECT pg_temp.deve_falhar($$
    INSERT INTO lancamento (id_lancamento, nome_lancamento, ano_lancamento, numero_musicas, id_genero)
    VALUES (900010, 'Negativo', 2020, -1, 1) $$, '23514', 'ck_lancamento_numero_musicas');

-- RN11: tipo de álbum fora do domínio.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "album" violates check constraint "ck_album_tipo"
-- DETAIL:  Failing row contains (900010, Standard, Podcast).
SELECT pg_temp.deve_falhar($$
    INSERT INTO album (id_album, versao, tipo) VALUES (900010, 'Standard', 'Podcast') $$, '23514', 'ck_album_tipo');

-- RN11: royalties acima de 100%.
-- Esperado: UPDATE rejeitado.
-- ERROR:  new row for relation "distribuidora" violates check constraint "ck_distribuidora_royalties"
-- DETAIL:  Failing row contains (15, 150.00).
SELECT pg_temp.deve_falhar($$
    UPDATE distribuidora SET royalties = 150 WHERE id_distribuidora = 15 $$, '23514', 'ck_distribuidora_royalties');

-- RN12: usuário sem nome.
-- Esperado: INSERT rejeitado.
-- ERROR:  null value in column "nome" of relation "usuario" violates not-null constraint
-- DETAIL:  Failing row contains (900010, null, 88888888801, 1995-01-01).
SELECT pg_temp.deve_falhar($$
    INSERT INTO usuario (id_usuario, nome, documento, data_nascimento)
    VALUES (900010, NULL, '88888888801', DATE '1995-01-01') $$, '23502');

-- RN12: música sem nome.
-- Esperado: INSERT rejeitado.
-- ERROR:  null value in column "nome_musica" of relation "musica" violates not-null constraint
-- DETAIL:  Failing row contains (900010, null, 200, 2020, 1, null, null).
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero)
    VALUES (900010, NULL, 200, 2020, 1) $$, '23502');

-- RN12: artista sem nome artístico.
-- Esperado: INSERT rejeitado.
-- ERROR:  null value in column "nome_artistico" of relation "artista" violates not-null constraint
-- DETAIL:  Failing row contains (3101, null, null, null, null, null).
SELECT pg_temp.deve_falhar($$
    INSERT INTO artista (id_artista, nome_artistico) VALUES (3101, NULL) $$, '23502');

-- RN12: integrante de banda sem função.
-- Esperado: INSERT rejeitado.
-- ERROR:  null value in column "funcao" of relation "artista_grupo" violates not-null constraint
-- DETAIL:  Failing row contains (101, 2, null).
SELECT pg_temp.deve_falhar($$
    INSERT INTO artista_grupo (id_artista, id_grupo, funcao) VALUES (101, 2, NULL) $$, '23502');

-- RN12: gênero com nome vazio.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "genero_musical" violates check constraint "ck_genero_nome_gen"
-- DETAIL:  Failing row contains (900010, ).
SELECT pg_temp.deve_falhar($$
    INSERT INTO genero_musical (id_genero, nome_gen) VALUES (900010, '') $$, '23514', 'ck_genero_nome_gen');

-- RN13: documento já cadastrado para o usuário 1.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_usuario_documento"
-- DETAIL:  Key (documento)=(00000007919) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO usuario (id_usuario, nome, documento, data_nascimento)
    VALUES (900010, 'Documento Repetido', '00000007919', DATE '1995-01-01') $$, '23505', 'uq_usuario_documento');

-- RN13: documento com 3 dígitos.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "usuario" violates check constraint "ck_usuario_documento"
-- DETAIL:  Failing row contains (900010, Documento Curto, 123, 1995-01-01).
SELECT pg_temp.deve_falhar($$
    INSERT INTO usuario (id_usuario, nome, documento, data_nascimento)
    VALUES (900010, 'Documento Curto', '123', DATE '1995-01-01') $$, '23514', 'ck_usuario_documento');

-- RN13: registro da empresa com 3 dígitos.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "empresa_musical" violates check constraint "ck_empresa_registro"
-- DETAIL:  Failing row contains (900010, Registro Curto, 123).
SELECT pg_temp.deve_falhar($$
    INSERT INTO empresa_musical (id_empresa, nome_emp, registro) VALUES (900010, 'Registro Curto', '123') $$,
    '23514', 'ck_empresa_registro');

-- RN13: registro já usado pela empresa 1.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_empresa_registro"
-- DETAIL:  Key (registro)=(00048271000117) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO empresa_musical (id_empresa, nome_emp, registro) VALUES (900010, 'Empresa Clone', '00048271000117') $$,
    '23505', 'uq_empresa_registro');

-- RN13: credencial já usada pelo assessor 1.
-- Esperado: UPDATE rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_assessor_credencial"
-- DETAIL:  Key (credencial)=(CRED-00001) already exists.
SELECT pg_temp.deve_falhar($$
    UPDATE assessor SET credencial = 'CRED-00001' WHERE id_assessor = 2 $$, '23505', 'uq_assessor_credencial');

-- RN13: apelido já usado pelo ouvinte 3101.
-- Esperado: UPDATE rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_ouvinte_apelido"
-- DETAIL:  Key (apelido)=(ouvinte_3101) already exists.
SELECT pg_temp.deve_falhar($$
    UPDATE ouvinte SET apelido = 'ouvinte_3101' WHERE id_ouvinte = 3102 $$, '23505', 'uq_ouvinte_apelido');

-- RN13: gênero Rock já cadastrado.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_genero_nome_gen"
-- DETAIL:  Key (nome_gen)=(Rock) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO genero_musical (id_genero, nome_gen) VALUES (900010, 'Rock') $$, '23505', 'uq_genero_nome_gen');

-- RN14: música com álbum e sem posição.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "musica" violates check constraint "ck_musica_album_posicao"
-- DETAIL:  Failing row contains (900010, Sem posição, 200, 2020, 1, 1, null).
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album)
    VALUES (900010, 'Sem posição', 200, 2020, 1, 1) $$, '23514', 'ck_musica_album_posicao');

-- RN14: música na posição 0 do álbum.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "musica" violates check constraint "ck_musica_posicao"
-- DETAIL:  Failing row contains (900010, Posição zero, 200, 2020, 1, 1, 0).
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
    VALUES (900010, 'Posição zero', 200, 2020, 1, 1, 0) $$, '23514', 'ck_musica_posicao');

-- RN15: a música 1 já é a música do single 20001.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_single_musica"
-- DETAIL:  Key (id_musica)=(1) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO single (id_single, id_musica) VALUES (900010, 1) $$, '23505', 'uq_single_musica');

-- RN16: outra música na posição 1 da playlist 1.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_playlist_musica_posicao"
-- DETAIL:  Key (id_playlist, posicao)=(1, 1) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO playlist_musica (id_playlist, id_musica, posicao) VALUES (1, 1, 1) $$,
    '23505', 'uq_playlist_musica_posicao');

-- RN16: posição 0 na playlist.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "playlist_musica" violates check constraint "ck_playlist_musica_posicao"
-- DETAIL:  Failing row contains (1, 1, 0).
SELECT pg_temp.deve_falhar($$
    INSERT INTO playlist_musica (id_playlist, id_musica, posicao) VALUES (1, 1, 0) $$,
    '23514', 'ck_playlist_musica_posicao');

-- RN17: visibilidade fora do domínio.
-- Esperado: INSERT rejeitado.
-- ERROR:  new row for relation "playlist" violates check constraint "ck_playlist_visibilidade"
-- DETAIL:  Failing row contains (900010, Teste, Secreta, 3101).
SELECT pg_temp.deve_falhar($$
    INSERT INTO playlist (id_playlist, nome_playlist, visibilidade, id_criador) VALUES (900010, 'Teste', 'Secreta', 3101) $$,
    '23514', 'ck_playlist_visibilidade');

-- RN17: playlist sem criador.
-- Esperado: INSERT rejeitado.
-- ERROR:  null value in column "id_criador" of relation "playlist" violates not-null constraint
-- DETAIL:  Failing row contains (900010, Sem criador, Pública, null).
SELECT pg_temp.deve_falhar($$
    INSERT INTO playlist (id_playlist, nome_playlist) VALUES (900010, 'Sem criador') $$, '23502');

-- RN17: criador que não é ouvinte (101 é artista).
-- Esperado: INSERT rejeitado.
-- ERROR:  insert or update on table "playlist" violates foreign key constraint "fk_playlist_criador"
-- DETAIL:  Key (id_criador)=(101) is not present in table "ouvinte".
SELECT pg_temp.deve_falhar($$
    INSERT INTO playlist (id_playlist, nome_playlist, id_criador) VALUES (900010, 'Teste', 101) $$,
    '23503', 'fk_playlist_criador');

-- RN18: artista com assessor inexistente.
-- Esperado: UPDATE rejeitado.
-- ERROR:  insert or update on table "artista" violates foreign key constraint "fk_artista_assessor"
-- DETAIL:  Key (id_assessor)=(999999) is not present in table "assessor".
SELECT pg_temp.deve_falhar($$
    UPDATE artista SET id_assessor = 999999 WHERE id_artista = 101 $$, '23503', 'fk_artista_assessor');

-- RN18: contrato de produção com a empresa 1, que é só gravadora.
-- Esperado: UPDATE rejeitado.
-- ERROR:  insert or update on table "artista" violates foreign key constraint "fk_artista_produtora"
-- DETAIL:  Key (id_produtora)=(1) is not present in table "produtora".
SELECT pg_temp.deve_falhar($$
    UPDATE artista SET id_produtora = 1 WHERE id_artista = 101 $$, '23503', 'fk_artista_produtora');

-- RN19: música com gênero inexistente.
-- Esperado: INSERT rejeitado.
-- ERROR:  insert or update on table "musica" violates foreign key constraint "fk_musica_genero"
-- DETAIL:  Key (id_genero)=(999) is not present in table "genero_musical".
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero)
    VALUES (900010, 'Sem gênero', 200, 2020, 999) $$, '23503', 'fk_musica_genero');

-- RN19: música em álbum inexistente.
-- Esperado: INSERT rejeitado.
-- ERROR:  insert or update on table "musica" violates foreign key constraint "fk_musica_album"
-- DETAIL:  Key (id_album)=(999999) is not present in table "album".
SELECT pg_temp.deve_falhar($$
    INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
    VALUES (900010, 'Sem álbum', 200, 2020, 1, 999999, 1) $$, '23503', 'fk_musica_album');

-- RN19: exclusão de álbum que ainda tem músicas (ON DELETE RESTRICT).
-- Esperado: DELETE rejeitado.
-- ERROR:  update or delete on table "album" violates foreign key constraint "fk_musica_album" on table "musica"
-- DETAIL:  Key (id_album)=(1) is still referenced from table "musica".
SELECT pg_temp.deve_falhar($$
    DELETE FROM album WHERE id_album = 1 $$, '23503', 'fk_musica_album');

-- RN19: exclusão da música de um single (ON DELETE RESTRICT).
-- Esperado: DELETE rejeitado.
-- ERROR:  update or delete on table "musica" violates foreign key constraint "fk_single_musica" on table "single"
-- DETAIL:  Key (id_musica)=(1) is still referenced from table "single".
SELECT pg_temp.deve_falhar($$
    DELETE FROM musica WHERE id_musica = 1 $$, '23503', 'fk_single_musica');

-- RN19: exclusão de artista com lançamento (ON DELETE RESTRICT).
-- Esperado: DELETE rejeitado.
-- ERROR:  update or delete on table "artista" violates foreign key constraint "fk_lancamento_artista_posse_artista" on table "lancamento_artista_posse"
-- DETAIL:  Key (id_artista)=(118) is still referenced from table "lancamento_artista_posse".
SELECT pg_temp.deve_falhar($$
    DELETE FROM artista WHERE id_artista = 118 $$, '23503');

-- RN19: exclusão de gênero em uso (ON DELETE RESTRICT).
-- Esperado: DELETE rejeitado.
-- ERROR:  update or delete on table "genero_musical" violates foreign key constraint "fk_lancamento_genero" on table "lancamento"
-- DETAIL:  Key (id_genero)=(1) is still referenced from table "lancamento".
SELECT pg_temp.deve_falhar($$
    DELETE FROM genero_musical WHERE id_genero = 1 $$, '23503');

-- RN20: a música 50803 já é favorita do ouvinte 3101.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "pk_favorito_musica"
-- DETAIL:  Key (id_ouvinte, id_musica)=(3101, 50803) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO favorito_musica (id_ouvinte, id_musica) VALUES (3101, 50803) $$, '23505', 'pk_favorito_musica');

-- RN21: duas reproduções do ouvinte 3108 no mesmo instante.
-- Esperado: INSERT rejeitado.
-- ERROR:  duplicate key value violates unique constraint "uq_reproducao_ouvinte_data"
-- DETAIL:  Key (id_ouvinte, data_hora)=(3108, 2025-01-01 00:02:00) already exists.
SELECT pg_temp.deve_falhar($$
    INSERT INTO reproducao (data_hora, id_ouvinte, id_musica)
    VALUES (TIMESTAMP '2025-01-01 00:02:00', 3108, 1) $$, '23505', 'uq_reproducao_ouvinte_data');

-- RN18: artista independente, sem assessor e sem contratos.
-- Esperado: aceito; a consulta retorna o artista 900001 com os contratos nulos.
INSERT INTO usuario (id_usuario, nome, documento, data_nascimento)
VALUES (900001, 'Artista Teste', '99999999901', DATE '1990-05-17');
INSERT INTO artista (id_artista, nome_artistico) VALUES (900001, 'Teste Sonoro');
SELECT * FROM artista WHERE id_artista = 900001;

-- RN18: a mesma empresa é gravadora e produtora e o artista a contrata nos dois papéis.
-- Esperado: aceito; id_gravadora = id_produtora = 900001.
INSERT INTO empresa_musical (id_empresa, nome_emp, registro) VALUES (900001, 'Empresa Teste', '99999999000199');
INSERT INTO gravadora (id_gravadora, estudio) VALUES (900001, 'Estúdio Teste');
INSERT INTO produtora (id_produtora, assinatura_est) VALUES (900001, 'Lo-fi');
UPDATE artista SET id_gravadora = 900001, id_produtora = 900001 WHERE id_artista = 900001;
SELECT id_artista, id_gravadora, id_produtora FROM artista WHERE id_artista = 900001;

-- RN14: música de single, sem álbum e sem posição.
-- Esperado: aceito.
INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero)
VALUES (900001, 'Faixa Avulsa', 180, 2020, 1);
SELECT * FROM musica WHERE id_musica = 900001;

-- RN17: playlist privada criada pelo ouvinte 3101.
-- Esperado: aceito.
INSERT INTO playlist (id_playlist, nome_playlist, visibilidade, id_criador) VALUES (900001, 'Minha Playlist', 'Privada', 3101);
SELECT * FROM playlist WHERE id_playlist = 900001;

-- RN19: exclusão do assessor 2 (ON DELETE SET NULL).
-- Esperado: aceito; os artistas dele continuam cadastrados e a contagem passa de 30 para 0.
SELECT count(*) AS artistas_do_assessor_2 FROM artista WHERE id_assessor = 2;
DELETE FROM assessor WHERE id_assessor = 2;
SELECT count(*) AS artistas_do_assessor_2 FROM artista WHERE id_assessor = 2;

-- RN19: a empresa 3 deixa de ser gravadora (ON DELETE SET NULL).
-- Esperado: aceito; nenhum artista fica ligado à gravadora 3 e a empresa 3 continua cadastrada.
DELETE FROM gravadora WHERE id_gravadora = 3;
SELECT (SELECT count(*) FROM artista WHERE id_gravadora = 3) AS artistas_gravadora_3,
       (SELECT count(*) FROM empresa_musical WHERE id_empresa = 3) AS empresa_3;

-- RN19: exclusão da empresa 9, que é gravadora e produtora (ON DELETE CASCADE e SET NULL).
-- Esperado: aceito; os dois papéis somem e os contratos dos artistas ficam nulos (todas as contagens 0).
DELETE FROM empresa_musical WHERE id_empresa = 9;
SELECT (SELECT count(*) FROM gravadora WHERE id_gravadora = 9) AS gravadora_9,
       (SELECT count(*) FROM produtora WHERE id_produtora = 9) AS produtora_9,
       (SELECT count(*) FROM artista WHERE id_gravadora = 9 OR id_produtora = 9) AS contratos;

-- RN19: exclusão da playlist 2 (ON DELETE CASCADE).
-- Esperado: aceito; as músicas e os ouvintes da playlist são desvinculados (contagens 0).
DELETE FROM playlist WHERE id_playlist = 2;
SELECT (SELECT count(*) FROM playlist_musica WHERE id_playlist = 2) AS musicas,
       (SELECT count(*) FROM playlist_ouvinte WHERE id_playlist = 2) AS ouvintes;

-- RN19: exclusão do usuário 3134, que é ouvinte (ON DELETE CASCADE).
-- Esperado: aceito; somem o papel de ouvinte, as playlists que ele criou, os favoritos e as reproduções (contagens 0).
DELETE FROM usuario WHERE id_usuario = 3134;
SELECT (SELECT count(*) FROM ouvinte WHERE id_ouvinte = 3134) AS ouvinte,
       (SELECT count(*) FROM playlist WHERE id_criador = 3134) AS playlists,
       (SELECT count(*) FROM favorito_musica WHERE id_ouvinte = 3134) AS favoritos,
       (SELECT count(*) FROM reproducao WHERE id_ouvinte = 3134) AS reproducoes;

-- RN19: alteração do id do usuário 3156 (ON UPDATE CASCADE).
-- Esperado: aceito; as playlists criadas por ele passam a ter id_criador = 900099.
SELECT count(*) AS playlists_de_3156 FROM playlist WHERE id_criador = 3156;
UPDATE usuario SET id_usuario = 900099 WHERE id_usuario = 3156;
SELECT count(*) AS playlists_de_900099 FROM playlist WHERE id_criador = 900099;

ROLLBACK;
