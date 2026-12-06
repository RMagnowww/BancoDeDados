SET client_encoding = 'UTF8';

BEGIN;

CREATE FUNCTION pg_temp.titulo_faixa(p_id INTEGER) RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $f$
    SELECT (ARRAY['Aurora','Maré','Farol','Saudade','Horizonte','Chuva','Estrela','Caminho',
                  'Segredo','Janela','Fogueira','Cometa','Brisa','Cantiga','Memória'])[1 + p_id % 15]
           || ' ' ||
           (ARRAY['Distante','de Domingo','Perdida','Azul','Eterna','Noturna','Dourada','do Norte',
                  'Sem Pressa','de Verão','Antiga','Clara','de Prata','Selvagem','Livre'])[1 + (p_id / 15) % 15]
           || CASE WHEN p_id > 225 THEN ' #' || (p_id / 225 + 1) ELSE '' END
$f$;

INSERT INTO genero_musical (id_genero, nome_gen) VALUES
 (1,'MPB'),(2,'Samba'),(3,'Bossa Nova'),(4,'Rock'),(5,'Pop'),
 (6,'Sertanejo'),(7,'Forró'),(8,'Funk'),(9,'Rap'),(10,'Eletrônica'),
 (11,'Jazz'),(12,'Blues'),(13,'Reggae'),(14,'Pagode'),(15,'Axé'),
 (16,'Gospel'),(17,'Clássica'),(18,'Indie'),(19,'Metal'),(20,'Folk'),
 (21,'Bolero');

INSERT INTO empresa_musical (id_empresa, nome_emp, registro)
SELECT t.n::integer,
       t.nome,
       lpad(((t.n * 48271) % 100000000)::text, 8, '0') || '0001' || lpad(((t.n * 17) % 100)::text, 2, '0')
FROM unnest(ARRAY[
    'Sol Nascente Discos','Vale Verde Records','Maré Alta Música','Estrela Dalva Produções','Ponte Sonora',
    'Oitava Alta Records','Cais do Som','Horizonte Azul Entretenimento','Lua Cheia Discos','Trilha Norte Music',
    'Ouro Velho Records','Cantiga Brasil','Batuque Digital','Serra Azul Produções','Rio Sonoro Distribuição',
    'Compasso Livre','Nova Onda Music','Acorde Mineiro','Brisa Musical','Fio de Prata Records',
    'Quintal Sonoro','Maracatu Digital','Eco Distribuidora','Pulso Urbano','Ciranda Distribuição',
    'Sinfonia Popular','Rota 040 Música','Girassol Discos','Cordel Digital','Vitrola Moderna'
]) WITH ORDINALITY AS t(nome, n);

INSERT INTO gravadora (id_gravadora, estudio)
SELECT g, 'Estúdio ' || (ARRAY['Central','Lagoa','Copacabana','Savassi','Pampulha','Ipanema'])[1 + g % 6] || ' ' || g
FROM generate_series(1, 12) AS g;

INSERT INTO produtora (id_produtora, assinatura_est)
SELECT g, (ARRAY['Analógica e crua','Pop polido','Lo-fi','Orquestral','Eletrônica minimalista'])[1 + g % 5]
FROM generate_series(8, 20) AS g;

INSERT INTO distribuidora (id_distribuidora, royalties)
SELECT g, 10 + (g % 15)
FROM generate_series(15, 30) AS g;

INSERT INTO usuario (id_usuario, nome, documento, data_nascimento)
SELECT n,
       w.pn[1 + n % 30] || ' ' || w.sn[1 + (n / 30) % 30],
       lpad(((n * 7919) % 99999999999)::text, 11, '0'),
       DATE '1955-01-01' + ((n * 37) % 16000)
FROM generate_series(1, 23100) AS n,
     (SELECT ARRAY['Ana','Bruno','Carla','Daniel','Eduarda','Felipe','Gabriela','Henrique','Isabela','João',
                   'Karina','Lucas','Mariana','Nicolas','Olívia','Paulo','Quésia','Rafael','Sofia','Thiago',
                   'Úrsula','Victor','Wesley','Ximena','Yasmin','Zeca','Beatriz','Caio','Débora','Eduardo'] AS pn,
             ARRAY['Silva','Souza','Oliveira','Santos','Pereira','Lima','Costa','Ferreira','Rodrigues','Almeida',
                   'Nascimento','Carvalho','Araújo','Ribeiro','Gomes','Martins','Rocha','Barbosa','Moreira','Cardoso',
                   'Teixeira','Cavalcanti','Dias','Castro','Campos','Freitas','Mendes','Nunes','Pinto','Machado'] AS sn) AS w;

INSERT INTO assessor (id_assessor, nome_pro, credencial)
SELECT u.id_usuario,
       'Assessoria ' || split_part(u.nome, ' ', 2) || ' ' || u.id_usuario,
       'CRED-' || lpad(u.id_usuario::text, 5, '0')
FROM usuario u
WHERE u.id_usuario BETWEEN 1 AND 100;

INSERT INTO ouvinte (id_ouvinte, apelido)
SELECT n, 'ouvinte_' || n
FROM generate_series(3101, 23100) AS n;

INSERT INTO artista (id_artista, nome_artistico, id_assessor, id_gravadora, id_produtora, id_distribuidora)
SELECT n,
       w.p1[1 + (n - 101) % 15] || ' ' || w.p2[1 + ((n - 101) / 15) % 15]
         || CASE WHEN (n - 101) / 225 > 0 THEN ' ' || ((n - 101) / 225 + 1) ELSE '' END,
       CASE WHEN n % 5 <> 0 THEN 1 + (n % 100) END,
       CASE WHEN n % 10 < 6 THEN 1 + (n % 12) END,
       CASE WHEN n % 3 = 0 THEN 8 + (n % 13) END,
       CASE WHEN n % 4 = 0 THEN 15 + (n % 16) END
FROM generate_series(101, 3100) AS n,
     (SELECT ARRAY['Luz','Sombra','Rio','Vento','Fogo','Mar','Terra','Céu','Noite','Dia','Lobo','Flor','Pedra','Sol','Lua'] AS p1,
             ARRAY['Azul','Selvagem','Elétrico','Tropical','Mineiro','Noturno','Livre','Eterno','Distante','Antigo','Novo',
                   'Cigano','Brasileiro','Dourado','Vermelho'] AS p2) AS w;

INSERT INTO grupo_banda (id_grupo, nome_banda)
SELECT g,
       'Banda ' || w.a1[1 + g % 10] || ' ' || w.a2[1 + (g / 10) % 10]
         || CASE WHEN g > 100 THEN ' ' || ((g - 1) / 100 + 1) ELSE '' END
FROM generate_series(1, 400) AS g,
     (SELECT ARRAY['do Vale','da Serra','do Mar','da Estrada','do Norte','do Sul','da Cidade','do Sertão','da Praia','da Noite'] AS a1,
             ARRAY['Elétrica','Acústica','Tropical','Urbana','Cigana','Livre','Azul','Dourada','Antiga','Nova'] AS a2) AS w;

INSERT INTO artista_grupo (id_artista, id_grupo, funcao)
SELECT 101 + ((g * 7 + k * 13) % 3000),
       g,
       (ARRAY['Vocalista','Guitarrista','Baixista','Baterista'])[1 + k]
FROM generate_series(1, 400) AS g
CROSS JOIN generate_series(0, 3) AS k;

INSERT INTO lancamento (id_lancamento, nome_lancamento, ano_lancamento, numero_musicas, id_genero)
SELECT a.n,
       CASE WHEN a.n = 1 THEN 'Die Lit'
            ELSE w.w1[1 + a.n % 10] || ' ' || w.w2[1 + (a.n / 10) % 10]
                 || CASE WHEN a.n > 100 THEN ' Vol. ' || ((a.n - 1) / 100 + 1) ELSE '' END
       END,
       1980 + (a.n % 46),
       8 + (a.n % 9),
       1 + (a.n % 20)
FROM generate_series(1, 20000) AS a(n),
     (SELECT ARRAY['Noites','Dias','Manhãs','Tardes','Ventos','Rios','Estradas','Sonhos','Cidades','Portos'] AS w1,
             ARRAY['de Verão','de Inverno','do Sertão','do Mar','da Serra','de Domingo','sem Fim','em Cores','de Outono','de Prata'] AS w2) AS w;

INSERT INTO album (id_album, versao, tipo)
SELECT a.n,
       (ARRAY['Standard','Deluxe','Remasterizada','Edição Especial'])[1 + a.n % 4],
       (ARRAY['Estúdio','Estúdio','Estúdio','Ao Vivo','Compilação','EP','Trilha Sonora'])[1 + a.n % 7]
FROM generate_series(1, 20000) AS a(n);

INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
SELECT x.id,
       pg_temp.titulo_faixa(x.id),
       120 + (x.id * 37) % 300,
       l.ano_lancamento,
       CASE WHEN x.pos % 7 = 0 THEN 1 + ((x.a + x.pos) % 20) ELSE l.id_genero END,
       x.a,
       x.pos
FROM (SELECT (row_number() OVER (ORDER BY a.n, t.pos))::integer AS id, a.n AS a, t.pos AS pos
      FROM generate_series(1, 20000) AS a(n)
      CROSS JOIN LATERAL generate_series(1, 8 + a.n % 9) AS t(pos)) AS x
JOIN lancamento l ON l.id_lancamento = x.a;

INSERT INTO musica (id_musica, nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album)
SELECT m.ult + s,
       pg_temp.titulo_faixa(m.ult + s),
       120 + ((m.ult + s) * 37) % 300,
       1990 + (s % 36),
       1 + (s % 20),
       NULL,
       NULL
FROM generate_series(2001, 12000) AS s,
     (SELECT max(id_musica) - 2000 AS ult FROM musica) AS m;

INSERT INTO lancamento (id_lancamento, nome_lancamento, ano_lancamento, numero_musicas, id_genero)
SELECT 20000 + s, m.nome_musica, m.ano_lancamento, 1, m.id_genero
FROM generate_series(1, 12000) AS s
JOIN musica m ON m.id_musica = CASE WHEN s <= 2000
                                     THEN (SELECT f.id_musica FROM musica f WHERE f.id_album = s AND f.posicao_album = 1)
                                     ELSE 237995 + s END;

INSERT INTO single (id_single, id_musica)
SELECT 20000 + s,
       CASE WHEN s <= 2000
            THEN (SELECT f.id_musica FROM musica f WHERE f.id_album = s AND f.posicao_album = 1)
            ELSE 237995 + s END
FROM generate_series(1, 12000) AS s;

INSERT INTO lancamento_artista_posse (id_lancamento, id_artista)
SELECT n, 101 + ((n * 17) % 2500) FROM generate_series(1, 20000) AS n
UNION
SELECT n, 101 + ((n * 17 + 5) % 2500) FROM generate_series(1, 20000) AS n WHERE n % 10 = 0
UNION
SELECT 20000 + s, CASE WHEN s <= 2000 THEN 101 + ((s * 17) % 2500) ELSE 101 + ((s * 13) % 3000) END
FROM generate_series(1, 12000) AS s;

INSERT INTO musica_artista_posse (id_musica, id_artista)
SELECT m.id_musica, p.id_artista
FROM musica m
JOIN lancamento_artista_posse p ON p.id_lancamento = m.id_album
UNION
SELECT s.id_musica, p.id_artista
FROM single s
JOIN lancamento_artista_posse p ON p.id_lancamento = s.id_single;

INSERT INTO musica_artista_participacao (id_musica, id_artista)
SELECT m.id_musica, 101 + ((m.id_musica * 31) % 3000)
FROM musica m
WHERE m.id_musica % 5 = 0
  AND NOT EXISTS (SELECT 1 FROM musica_artista_posse p
                  WHERE p.id_musica = m.id_musica
                    AND p.id_artista = 101 + ((m.id_musica * 31) % 3000));

INSERT INTO musica_artista_producao (id_musica, id_artista)
SELECT m.id_musica, 101 + ((m.id_musica * 53) % 3000)
FROM musica m
WHERE m.id_musica % 3 = 0;

INSERT INTO musica_artista_composicao (id_musica, id_artista)
SELECT m.id_musica, 101 + ((m.id_musica * 7) % 3000)
FROM musica m
UNION ALL
SELECT m.id_musica, 101 + ((m.id_musica * 7 + 11) % 3000)
FROM musica m
WHERE m.id_musica % 4 = 0;

INSERT INTO playlist (id_playlist, nome_playlist, visibilidade, id_criador)
SELECT p.n,
       w.l1[1 + p.n % 10] || ' ' || w.l2[1 + (p.n / 10) % 10]
         || CASE WHEN p.n > 100 THEN ' ' || ((p.n - 1) / 100 + 1) ELSE '' END,
       CASE WHEN p.n % 4 = 0 THEN 'Privada' ELSE 'Pública' END,
       3101 + ((p.n * 11) % 17000)
FROM generate_series(1, 40000) AS p(n),
     (SELECT ARRAY['Treino','Estudo','Churrasco','Viagem','Madrugada','Domingo','Foco','Festa','Road Trip','Relax'] AS l1,
             ARRAY['Pesado','Tranquilo','Clássicos','Favoritas','Novidades','Nostalgia','Brasil','Internacional','Acústico','Mix'] AS l2) AS w;

INSERT INTO playlist_ouvinte (id_playlist, id_ouvinte)
SELECT id_playlist, id_criador FROM playlist
UNION ALL
SELECT id_playlist, 3101 + ((id_playlist * 11 + 1) % 17000)
FROM playlist
WHERE id_playlist % 10 = 5;

INSERT INTO playlist_musica (id_playlist, id_musica, posicao)
SELECT p.n,
       1 + ((p.n * 131 + t.pos * 977) % m.total),
       t.pos
FROM generate_series(1, 39997) AS p(n)
CROSS JOIN LATERAL generate_series(1, 5 + p.n % 16) AS t(pos)
CROSS JOIN (SELECT max(id_musica) AS total FROM musica) AS m
UNION ALL
SELECT p.n, t.pos, t.pos
FROM generate_series(39998, 40000) AS p(n)
CROSS JOIN generate_series(1, 9) AS t(pos)
UNION ALL
SELECT p.n, p.n + t.pos * 50, 9 + t.pos
FROM generate_series(39998, 40000) AS p(n)
CROSS JOIN generate_series(1, 3) AS t(pos);

INSERT INTO favorito_musica (id_ouvinte, id_musica)
SELECT o, 1 + ((o * 97 + k * 50021) % m.total)
FROM generate_series(3101, 23100) AS o
CROSS JOIN generate_series(0, 4) AS k
CROSS JOIN (SELECT max(id_musica) AS total FROM musica) AS m;

INSERT INTO favorito_album (id_ouvinte, id_album)
SELECT o, 1 + ((o * 13 + k * 7001) % 20000)
FROM generate_series(3101, 23100) AS o
CROSS JOIN generate_series(0, 1) AS k;

INSERT INTO favorito_artista (id_ouvinte, id_artista)
SELECT o, 101 + ((o * 29 + k * 997) % 3000)
FROM generate_series(3101, 23100) AS o
CROSS JOIN generate_series(0, 2) AS k
WHERE o % 2 = 0;

INSERT INTO reproducao (data_hora, id_ouvinte, id_musica)
SELECT TIMESTAMP '2025-01-01 00:00:00' + i * INTERVAL '2 minutes',
       3101 + ((i * 7) % 20000),
       1 + ((i * 7919) % m.total)
FROM generate_series(1, 200000) AS i
CROSS JOIN (SELECT max(id_musica) AS total FROM musica) AS m;

SELECT setval(pg_get_serial_sequence('usuario', 'id_usuario'), (SELECT max(id_usuario) FROM usuario));
SELECT setval(pg_get_serial_sequence('empresa_musical', 'id_empresa'), (SELECT max(id_empresa) FROM empresa_musical));
SELECT setval(pg_get_serial_sequence('grupo_banda', 'id_grupo'), (SELECT max(id_grupo) FROM grupo_banda));
SELECT setval(pg_get_serial_sequence('genero_musical', 'id_genero'), (SELECT max(id_genero) FROM genero_musical));
SELECT setval(pg_get_serial_sequence('lancamento', 'id_lancamento'), (SELECT max(id_lancamento) FROM lancamento));
SELECT setval(pg_get_serial_sequence('musica', 'id_musica'), (SELECT max(id_musica) FROM musica));
SELECT setval(pg_get_serial_sequence('playlist', 'id_playlist'), (SELECT max(id_playlist) FROM playlist));

COMMIT;

ANALYZE;

SELECT 'usuario' AS tabela, count(*) AS linhas FROM usuario
UNION ALL SELECT 'assessor', count(*) FROM assessor
UNION ALL SELECT 'artista', count(*) FROM artista
UNION ALL SELECT 'ouvinte', count(*) FROM ouvinte
UNION ALL SELECT 'empresa_musical', count(*) FROM empresa_musical
UNION ALL SELECT 'gravadora', count(*) FROM gravadora
UNION ALL SELECT 'produtora', count(*) FROM produtora
UNION ALL SELECT 'distribuidora', count(*) FROM distribuidora
UNION ALL SELECT 'grupo_banda', count(*) FROM grupo_banda
UNION ALL SELECT 'artista_grupo', count(*) FROM artista_grupo
UNION ALL SELECT 'genero_musical', count(*) FROM genero_musical
UNION ALL SELECT 'lancamento', count(*) FROM lancamento
UNION ALL SELECT 'album', count(*) FROM album
UNION ALL SELECT 'single', count(*) FROM single
UNION ALL SELECT 'musica', count(*) FROM musica
UNION ALL SELECT 'lancamento_artista_posse', count(*) FROM lancamento_artista_posse
UNION ALL SELECT 'musica_artista_posse', count(*) FROM musica_artista_posse
UNION ALL SELECT 'musica_artista_participacao', count(*) FROM musica_artista_participacao
UNION ALL SELECT 'musica_artista_producao', count(*) FROM musica_artista_producao
UNION ALL SELECT 'musica_artista_composicao', count(*) FROM musica_artista_composicao
UNION ALL SELECT 'playlist', count(*) FROM playlist
UNION ALL SELECT 'playlist_musica', count(*) FROM playlist_musica
UNION ALL SELECT 'playlist_ouvinte', count(*) FROM playlist_ouvinte
UNION ALL SELECT 'favorito_musica', count(*) FROM favorito_musica
UNION ALL SELECT 'favorito_album', count(*) FROM favorito_album
UNION ALL SELECT 'favorito_artista', count(*) FROM favorito_artista
UNION ALL SELECT 'reproducao', count(*) FROM reproducao
ORDER BY linhas DESC;
