SET client_encoding = 'UTF8';

-- ================================================================
-- E5/E6 - Consultas SQL (Seção 6 do relatório)
-- Sistema de Gestão de Streaming de Músicas - DCC 060 - Grupo 16
-- Base: 01_esquema.sql + 02_carga.sql (PostgreSQL 16.15).
--
-- Cobertura dos requisitos mínimos:
--   Mínimo de 12 consultas ......... 18 consultas
--   Junção em quatro formas ........ 13 a 16 (produto cartesiano com WHERE,
--                                    INNER JOIN ... ON, EXISTS e IN)
--   Junção externa ................. 2 (LEFT), 3 (RIGHT) e 4 (FULL OUTER)
--   Diferença ...................... 5 (IN e NOT IN)
--   Divisão ........................ 6 (dois NOT EXISTS aninhados)
--   GROUP BY com HAVING ............ 8 e 17
--   Subconsulta correlacionada ..... 6, 9 e 10
--   Retorna ao menos uma linha ..... todas, conferido sobre a carga
-- ================================================================

-- ----------------------------------------------------------------
-- Consulta 1 - INNER JOIN
-- Pergunta: Liste as músicas pertencentes a álbuns do gênero 'Rock' lançados em 2025 com duração superior a 400 segundos, exibindo música, duração, posição na tracklist e nome do álbum.
-- Recursos: INNER JOIN entre musica, lancamento e genero_musical, com filtro seletivo e ordenação.
-- ----------------------------------------------------------------
SELECT m.nome_musica,
       m.duracao,
       m.posicao_album,
       l.nome_lancamento AS album,
       l.ano_lancamento
FROM musica m
INNER JOIN lancamento l ON l.id_lancamento = m.id_album
INNER JOIN genero_musical gm ON gm.id_genero = m.id_genero
WHERE gm.nome_gen = 'Rock'
  AND l.ano_lancamento = 2025
  AND m.duracao > 400
ORDER BY l.nome_lancamento, m.posicao_album;

-- ----------------------------------------------------------------
-- Consulta 2 - LEFT JOIN
-- Pergunta: Liste todos os álbuns cadastrados e, quando houver, o nome do artista responsável por ele.
-- Recursos: LEFT JOIN de album (via lancamento) com lancamento_artista_posse e artista.
-- Esperado: 22.000 linhas.
-- ----------------------------------------------------------------
SELECT l.id_lancamento, l.nome_lancamento, a.nome_artistico
FROM album alb
INNER JOIN lancamento l ON l.id_lancamento = alb.id_album
LEFT JOIN lancamento_artista_posse lap ON lap.id_lancamento = l.id_lancamento
LEFT JOIN artista a ON a.id_artista = lap.id_artista;

-- ----------------------------------------------------------------
-- Consulta 3 - RIGHT JOIN
-- Pergunta: Liste todos os artistas cadastrados e, quando houver, o nome da música que eles compuseram (usando a tabela de composição).
-- Recursos: RIGHT JOIN encadeado: musica_artista_composicao e artista mantêm todas as linhas do lado direito.
-- Esperado: 312.493 linhas.
-- ----------------------------------------------------------------
SELECT a.id_artista, a.nome_artistico, m.nome_musica
FROM musica m
RIGHT JOIN musica_artista_composicao mac ON mac.id_musica = m.id_musica
RIGHT JOIN artista a ON a.id_artista = mac.id_artista;

-- ----------------------------------------------------------------
-- Consulta 4 - FULL OUTER JOIN
-- Pergunta: Para artistas que buscam serviços de gravação e produção, quais empresas musicais atuam como gravadora, como produtora ou em ambos os papéis, informando seu estúdio e sua assinatura estética?
-- Recursos: FULL OUTER JOIN entre gravadora e produtora (especializações sobrepostas de empresa_musical).
-- Esperado: 20 linhas (empresas 1 a 20).
-- ----------------------------------------------------------------
SELECT em.id_empresa,
       em.nome_emp,
       g.estudio,
       p.assinatura_est,
       CASE
           WHEN g.id_gravadora IS NOT NULL AND p.id_produtora IS NOT NULL THEN 'Gravadora e Produtora'
           WHEN g.id_gravadora IS NOT NULL THEN 'Somente Gravadora'
           ELSE 'Somente Produtora'
       END AS atuacao
FROM gravadora g
FULL OUTER JOIN produtora p ON p.id_produtora = g.id_gravadora
INNER JOIN empresa_musical em ON em.id_empresa = COALESCE(g.id_gravadora, p.id_produtora)
ORDER BY em.id_empresa;

-- ----------------------------------------------------------------
-- Consulta 5 - IN e NOT IN (diferença)
-- Pergunta: Quais são os nomes artísticos dos artistas que lançaram singles, mas nunca lançaram álbuns?
-- Recursos: Diferença de conjuntos com IN e NOT IN: artistas com single menos artistas com álbum.
-- Esperado: 500 linhas.
-- ----------------------------------------------------------------
SELECT a.nome_artistico
FROM artista a
WHERE a.id_artista IN (
    SELECT lap.id_artista
    FROM lancamento_artista_posse lap
    INNER JOIN single s ON s.id_single = lap.id_lancamento
)
AND a.id_artista NOT IN (
    SELECT lap.id_artista
    FROM lancamento_artista_posse lap
    INNER JOIN album alb ON alb.id_album = lap.id_lancamento
);

-- ----------------------------------------------------------------
-- Consulta 6 - DIVISÃO
-- Pergunta: Quais são os nomes das playlists que contêm todas as músicas do álbum "Die Lit"?
-- Recursos: Divisão com dois NOT EXISTS aninhados (não existe música de "Die Lit" que a playlist não tenha). Subconsulta correlacionada.
-- Esperado: 3 linhas.
-- ----------------------------------------------------------------
SELECT p.nome_playlist
FROM playlist p
WHERE NOT EXISTS (
    SELECT *
    FROM musica m
    INNER JOIN lancamento l ON l.id_lancamento = m.id_album
    WHERE l.nome_lancamento = 'Die Lit'
      AND NOT EXISTS (
        SELECT *
        FROM playlist_musica pm
        WHERE pm.id_playlist = p.id_playlist
          AND pm.id_musica = m.id_musica
    )
);

-- ----------------------------------------------------------------
-- Consulta 7 - GROUP BY
-- Pergunta: Para cada gênero musical, exiba o nome do gênero e a quantidade total de músicas cadastradas nele (inclusive os gêneros sem nenhuma música).
-- Recursos: GROUP BY com COUNT sobre LEFT JOIN, para que gêneros sem música apareçam com 0.
-- Esperado: 21 linhas.
-- ----------------------------------------------------------------
SELECT g.nome_gen, COUNT(m.id_musica) AS total_musicas
FROM genero_musical g
LEFT JOIN musica m ON m.id_genero = g.id_genero
GROUP BY g.id_genero, g.nome_gen;

-- ----------------------------------------------------------------
-- Consulta 8 - GROUP BY e HAVING
-- Pergunta: Liste o nome dos álbuns que possuem mais de 10 músicas cadastradas.
-- Recursos: GROUP BY com HAVING COUNT(...) > 10 sobre a junção de lancamento e musica.
-- Esperado: 13.332 linhas.
-- ----------------------------------------------------------------
SELECT l.nome_lancamento
FROM lancamento l
INNER JOIN musica m ON m.id_album = l.id_lancamento
GROUP BY l.id_lancamento, l.nome_lancamento
HAVING COUNT(m.id_musica) > 10;

-- ----------------------------------------------------------------
-- Consulta 9 - SUBCONSULTA CORRELACIONADA (EXISTS)
-- Pergunta: Liste o apelido dos ouvintes que já adicionaram pelo menos uma música em alguma de suas playlists.
-- Recursos: EXISTS correlacionado: a subconsulta usa o.id_ouvinte, da consulta externa.
-- Esperado: 17.000 linhas.
-- ----------------------------------------------------------------
SELECT o.apelido
FROM ouvinte o
WHERE EXISTS (
    SELECT *
    FROM playlist_ouvinte po
    INNER JOIN playlist_musica pm ON pm.id_playlist = po.id_playlist
    WHERE po.id_ouvinte = o.id_ouvinte
);

-- ----------------------------------------------------------------
-- Consulta 10 - SUBCONSULTA CORRELACIONADA (NOT EXISTS)
-- Pergunta: Liste o nome artístico dos artistas que nunca participaram (feat) de nenhuma música e nunca produziram nenhuma música.
-- Recursos: NOT EXISTS correlacionado, duas vezes: uma sobre musica_artista_participacao e outra sobre musica_artista_producao.
-- Esperado: 1.600 linhas.
-- ----------------------------------------------------------------
SELECT a.nome_artistico
FROM artista a
WHERE NOT EXISTS (
    SELECT * FROM musica_artista_participacao part WHERE part.id_artista = a.id_artista
)
AND NOT EXISTS (
    SELECT * FROM musica_artista_producao prod WHERE prod.id_artista = a.id_artista
);

-- ----------------------------------------------------------------
-- Consulta 11 - SUBCONSULTA COM IN
-- Pergunta: Quais são os nomes dos álbuns que contêm pelo menos uma música com duração superior a 5 minutos (300 segundos)?
-- Recursos: IN com subconsulta não correlacionada sobre musica.
-- Esperado: 20.000 linhas.
-- ----------------------------------------------------------------
SELECT l.nome_lancamento
FROM lancamento l
WHERE l.id_lancamento IN (
    SELECT m.id_album
    FROM musica m
    WHERE m.duracao > 300
);

-- ----------------------------------------------------------------
-- Consulta 12 - FILTRO COM DATAS
-- Pergunta: Liste o nome e o ano de lançamento dos álbuns lançados nos últimos 5 anos em relação à data corrente, do mais recente para o mais antigo.
-- Recursos: Filtro dinâmico por faixa de anos com BETWEEN usando EXTRACT(YEAR FROM CURRENT_DATE) e ORDER BY.
-- Esperado: 1.736 linhas (considerando o ano corrente 2026: janela 2022 a 2026).
-- ----------------------------------------------------------------
SELECT l.nome_lancamento, l.ano_lancamento
FROM lancamento l
INNER JOIN album alb ON alb.id_album = l.id_lancamento
WHERE l.ano_lancamento BETWEEN EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER - 4
                           AND EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER
ORDER BY l.ano_lancamento DESC, l.nome_lancamento;

-- ----------------------------------------------------------------
-- Consulta 13 - JUNÇÃO EM 4 FORMAS (1/4): produto cartesiano e WHERE
-- Pergunta: Quais artistas (id e nome artístico) têm contrato com a gravadora do estúdio 'Estúdio Lagoa 1'?
-- Recursos: Forma 1: FROM com duas tabelas separadas por vírgula e a condição de junção no WHERE.
-- Esperado: 150 linhas.
-- ----------------------------------------------------------------
SELECT a.id_artista, a.nome_artistico
FROM artista a, gravadora g
WHERE a.id_gravadora = g.id_gravadora
  AND g.estudio = 'Estúdio Lagoa 1'
ORDER BY a.id_artista;

-- ----------------------------------------------------------------
-- Consulta 14 - JUNÇÃO EM 4 FORMAS (2/4): INNER JOIN ... ON
-- Pergunta: Quais artistas (id e nome artístico) têm contrato com a gravadora do estúdio 'Estúdio Lagoa 1'?
-- Recursos: Forma 2: INNER JOIN com a condição na cláusula ON.
-- Esperado: 150 linhas.
-- ----------------------------------------------------------------
SELECT a.id_artista, a.nome_artistico
FROM artista a
INNER JOIN gravadora g ON g.id_gravadora = a.id_gravadora
WHERE g.estudio = 'Estúdio Lagoa 1'
ORDER BY a.id_artista;

-- ----------------------------------------------------------------
-- Consulta 15 - JUNÇÃO EM 4 FORMAS (3/4): subconsulta com EXISTS
-- Pergunta: Quais artistas (id e nome artístico) têm contrato com a gravadora do estúdio 'Estúdio Lagoa 1'?
-- Recursos: Forma 3: a junção expressa como EXISTS correlacionado, sem JOIN.
-- Esperado: 150 linhas.
-- ----------------------------------------------------------------
SELECT a.id_artista, a.nome_artistico
FROM artista a
WHERE EXISTS (
    SELECT *
    FROM gravadora g
    WHERE g.id_gravadora = a.id_gravadora
      AND g.estudio = 'Estúdio Lagoa 1'
)
ORDER BY a.id_artista;

-- ----------------------------------------------------------------
-- Consulta 16 - JUNÇÃO EM 4 FORMAS (4/4): subconsulta com IN
-- Pergunta: Quais artistas (id e nome artístico) têm contrato com a gravadora do estúdio 'Estúdio Lagoa 1'?
-- Recursos: Forma 4: a junção expressa como pertinência a conjunto (IN com subconsulta), sem JOIN.
-- Esperado: 150 linhas.
-- ----------------------------------------------------------------
SELECT a.id_artista, a.nome_artistico
FROM artista a
WHERE a.id_gravadora IN (
    SELECT g.id_gravadora
    FROM gravadora g
    WHERE g.estudio = 'Estúdio Lagoa 1'
)
ORDER BY a.id_artista;

-- ----------------------------------------------------------------
-- Consulta 17 - GROUP BY e HAVING
-- Pergunta: Quais gêneros musicais têm mais de 12.500 músicas cadastradas e qual é a duração média (em segundos) delas?
-- Recursos: GROUP BY com HAVING COUNT(*) > 12500 e função de agregação AVG.
-- Esperado: 8 linhas.
-- ----------------------------------------------------------------
SELECT g.nome_gen, COUNT(*) AS total_musicas, AVG(m.duracao) AS duracao_media
FROM genero_musical g
INNER JOIN musica m ON m.id_genero = g.id_genero
GROUP BY g.id_genero, g.nome_gen
HAVING COUNT(*) > 12500;

-- ----------------------------------------------------------------
-- Consulta 18 - HISTÓRICO DE REPRODUÇÃO POR MÚSICA (beneficiada por índice)
-- Pergunta: Liste as últimas 10 reproduções registradas para a música de ID 2, mostrando o apelido do ouvinte, o nome da música e a data/hora.
-- Recursos: INNER JOIN entre reproducao, ouvinte e musica com filtro seletivo em tabela de 200.000 linhas e ORDER BY DESC LIMIT.
-- Esperado: 1 linha.
-- ----------------------------------------------------------------
SELECT o.apelido,
       m.nome_musica,
       r.data_hora
FROM reproducao r
INNER JOIN ouvinte o ON o.id_ouvinte = r.id_ouvinte
INNER JOIN musica m ON m.id_musica = r.id_musica
WHERE r.id_musica = 2
ORDER BY r.data_hora DESC
LIMIT 10;