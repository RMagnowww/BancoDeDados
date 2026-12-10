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