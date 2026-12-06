SET client_encoding = 'UTF8';

-- ================================================================
-- E5 - Visões (item 7.1 do relatório)
-- Sistema de Gestão de Streaming de Músicas - DCC 060 - Grupo 16
-- Base: a da E4 (01_esquema.sql + 02_carga.sql), PostgreSQL.
--
-- Quatro visões, uma para cada perfil de usuário da seção 1.2 do
-- relatório. Cada visão traz o ator que a acessa, o objetivo e a
-- análise de atualizabilidade.
--
-- Critério de atualizabilidade (Aula 17): a visão permite INSERT, UPDATE
-- e DELETE quando tem uma só relação no FROM, não usa funções de
-- agregação, não foi criada com GROUP BY, HAVING, LIMIT, OFFSET,
-- DISTINCT, WITH, UNION, INTERSECT ou EXCEPT e não é materializada.
--
-- O acesso do ator é dado com GRANT SELECT na visão (comentado abaixo de
-- cada uma, pois depende de o usuário do banco já existir).
-- ================================================================

BEGIN;

-- ----------------------------------------------------------------
-- Visão 1 - vw_playlist_publica
-- Ator: Ouvinte (usuário comum), ao buscar e organizar playlists.
-- Objetivo: expõe só as playlists públicas e esconde a coluna
--   visibilidade, de modo que o ouvinte trabalha apenas com o que pode
--   ver (RN09). A aplicação do ouvinte consulta a visão, e não a tabela.
-- Atualizável? SIM. Tem uma só relação no FROM (playlist), não tem
--   agregação, GROUP BY, DISTINCT nem os demais itens proibidos, e não é
--   materializada. Aceita INSERT, UPDATE e DELETE. No INSERT a coluna
--   oculta visibilidade recebe o DEFAULT 'Pública' da tabela, então a
--   linha inserida continua aparecendo na visão.
-- ----------------------------------------------------------------
CREATE VIEW vw_playlist_publica AS
SELECT p.id_playlist, p.nome_playlist, p.id_criador
FROM playlist p
WHERE p.visibilidade = 'Pública';

-- GRANT SELECT, INSERT, UPDATE, DELETE ON vw_playlist_publica TO ouvinte_app;

-- ----------------------------------------------------------------
-- Visão 2 - vw_obras_artista
-- Ator: Artista, ao consultar o próprio catálogo (usa
--   WHERE id_artista = <seu id>).
-- Objetivo: junta, numa só relação, as músicas de que o artista é
--   dono (musica_artista_posse) com o gênero, o álbum e a posição na
--   tracklist. Evita que o artista escreva a junção de quatro tabelas.
--   As músicas avulsas (sem álbum) aparecem com álbum e posição NULL.
-- Atualizável? NÃO. Tem quatro relações no FROM (musica_artista_posse,
--   musica, genero_musical e lancamento), e a regra exige uma só. Só
--   consulta.
-- ----------------------------------------------------------------
CREATE VIEW vw_obras_artista AS
SELECT map.id_artista,
       m.id_musica,
       m.nome_musica,
       m.duracao,
       gm.nome_gen       AS genero,
       l.nome_lancamento AS album,
       m.posicao_album
FROM musica_artista_posse map
INNER JOIN musica m          ON m.id_musica = map.id_musica
INNER JOIN genero_musical gm ON gm.id_genero = m.id_genero
LEFT JOIN  lancamento l      ON l.id_lancamento = m.id_album;

-- GRANT SELECT ON vw_obras_artista TO artista_app;

-- ----------------------------------------------------------------
-- Visão 3 - vw_resumo_gravadora
-- Ator: Gravadora, ao acompanhar o próprio catálogo de artistas.
-- Objetivo: resume por gravadora quantos artistas têm contrato e
--   quantos lançamentos eles têm. A gravadora vê números, sem acesso às
--   linhas dos outros artistas nem aos dados cadastrais deles. Os
--   lançamentos são contados sem repetição (COUNT DISTINCT), pois um
--   lançamento pode ter mais de um artista.
-- Atualizável? NÃO. Usa função de agregação (COUNT), GROUP BY e várias
--   relações no FROM. Cada linha resume várias linhas das tabelas de
--   origem, e uma contagem não pode ser alterada diretamente. Só consulta.
-- ----------------------------------------------------------------
CREATE VIEW vw_resumo_gravadora AS
SELECT g.id_gravadora,
       g.estudio,
       COUNT(DISTINCT a.id_artista)      AS total_artistas,
       COUNT(DISTINCT lap.id_lancamento) AS total_lancamentos
FROM gravadora g
LEFT JOIN artista a                    ON a.id_gravadora = g.id_gravadora
LEFT JOIN lancamento_artista_posse lap ON lap.id_artista = a.id_artista
GROUP BY g.id_gravadora, g.estudio;

-- GRANT SELECT ON vw_resumo_gravadora TO gravadora_app;

-- ----------------------------------------------------------------
-- Visão 4 - vw_cadastro_artista
-- Ator: Administrador do Sistema, ao auditar os cadastros.
-- Objetivo: reúne os dados de Usuário (tabela pai) e de Artista
--   (tabela filha) numa só relação, para conferir o cadastro sem escrever
--   a junção. Traz o documento e a data de nascimento, que são dados
--   pessoais, então só o administrador a acessa.
-- Atualizável? NÃO. Tem duas relações no FROM (usuario e artista). A
--   alteração do cadastro é feita nas próprias tabelas. Só consulta.
-- ----------------------------------------------------------------
CREATE VIEW vw_cadastro_artista AS
SELECT a.id_artista,
       u.nome,
       a.nome_artistico,
       u.documento,
       u.data_nascimento
FROM artista a
INNER JOIN usuario u ON u.id_usuario = a.id_artista;

-- GRANT SELECT ON vw_cadastro_artista TO administrador_app;

COMMIT;

-- ================================================================
-- Verificação das visões. Tudo abaixo é desfeito no ROLLBACK final.
-- Cada tentativa de UPDATE em visão não atualizável vem entre um
-- SAVEPOINT e um ROLLBACK TO, para o erro não encerrar a transação.
-- ================================================================

BEGIN;

-- Visão 1: só as playlists públicas.
-- Esperado: 30000 (das 40000 playlists, 10000 são privadas).
SELECT count(*) AS playlists_publicas FROM vw_playlist_publica;

-- Visão 1: INSERT pela visão.
-- Esperado: INSERT 0 1; a linha entra na tabela com visibilidade 'Pública'.
INSERT INTO vw_playlist_publica (id_playlist, nome_playlist, id_criador)
VALUES (900010, 'Playlist de teste da visão', 3101);
SELECT id_playlist, nome_playlist, visibilidade FROM playlist WHERE id_playlist = 900010;

-- Visão 1: UPDATE pela visão numa playlist pública.
-- Esperado: UPDATE 1.
UPDATE vw_playlist_publica SET nome_playlist = 'Playlist de teste renomeada'
WHERE id_playlist = 900010;

-- Visão 1: UPDATE pela visão numa playlist privada (a playlist 4 é Privada).
-- Esperado: UPDATE 0, pois a linha não existe para a visão.
UPDATE vw_playlist_publica SET nome_playlist = 'Não deve alterar'
WHERE id_playlist = 4;

-- Visão 1: DELETE pela visão.
-- Esperado: DELETE 1.
DELETE FROM vw_playlist_publica WHERE id_playlist = 900010;

-- Visão 2: obras do artista 101.
-- Esperado: 104 músicas; as 3 primeiras abaixo são do álbum "Noites de Verão Vol. 25".
SELECT count(*) AS obras_do_artista_101 FROM vw_obras_artista WHERE id_artista = 101;
SELECT * FROM vw_obras_artista WHERE id_artista = 101 ORDER BY id_musica LIMIT 3;

-- Visão 2: UPDATE pela visão.
-- Esperado: ERROR:  cannot update view "vw_obras_artista"
SAVEPOINT sp_visao2;
UPDATE vw_obras_artista SET nome_musica = 'Alterada' WHERE id_musica = 29986;
ROLLBACK TO sp_visao2;

-- Visão 3: resumo das gravadoras.
-- Esperado: 12 linhas, cada uma com 150 artistas.
SELECT * FROM vw_resumo_gravadora ORDER BY id_gravadora;

-- Visão 3: UPDATE pela visão.
-- Esperado: ERROR:  cannot update view "vw_resumo_gravadora"
SAVEPOINT sp_visao3;
UPDATE vw_resumo_gravadora SET total_artistas = 0 WHERE id_gravadora = 1;
ROLLBACK TO sp_visao3;

-- Visão 4: cadastro dos artistas.
-- Esperado: 3000 artistas; as 3 primeiras linhas abaixo são dos artistas 101, 102 e 103.
SELECT count(*) AS artistas_cadastrados FROM vw_cadastro_artista;
SELECT * FROM vw_cadastro_artista ORDER BY id_artista LIMIT 3;

-- Visão 4: UPDATE pela visão.
-- Esperado: ERROR:  cannot update view "vw_cadastro_artista"
SAVEPOINT sp_visao4;
UPDATE vw_cadastro_artista SET nome_artistico = 'Alterado' WHERE id_artista = 101;
ROLLBACK TO sp_visao4;

ROLLBACK;
