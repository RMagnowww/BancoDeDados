import os
import psycopg2
import psycopg2.extras
from flask import Flask, flash, redirect, render_template, request, url_for

app = Flask(__name__)
app.secret_key = os.environ.get("FLASK_SECRET_KEY", "dcc060-grupo16-dev")


def get_connection():
    """Abre conexão com o banco PostgreSQL usando variáveis de ambiente ou valores padrão."""
    return psycopg2.connect(
        host=os.environ.get("PGHOST", "localhost"),
        port=os.environ.get("PGPORT", "5432"),
        dbname=os.environ.get("PGDATABASE", "streaming_musicas"),
        user=os.environ.get("PGUSER", "postgres"),
        password=os.environ.get("PGPASSWORD", "postgres"),
    )


def carregar_opcoes_formulario(conn):
    with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
        cur.execute("SELECT id_genero, nome_gen FROM genero_musical ORDER BY nome_gen;")
        generos = cur.fetchall()

        cur.execute(
            """
            SELECT l.id_lancamento, l.nome_lancamento, l.ano_lancamento, l.numero_musicas
            FROM lancamento l
            INNER JOIN album a ON a.id_album = l.id_lancamento
            ORDER BY l.id_lancamento
            LIMIT 50;
            """
        )
        albuns = cur.fetchall()

        cur.execute(
            """
            SELECT id_artista, nome_artistico
            FROM artista
            ORDER BY id_artista
            LIMIT 50;
            """
        )
        artistas = cur.fetchall()

    return generos, albuns, artistas


@app.route("/")
def index():
    return redirect(url_for("consultar"))


@app.route("/inserir", methods=["GET", "POST"])
def inserir():
    conn = get_connection()
    try:
        if request.method == "POST":
            nome_musica = request.form.get("nome_musica", "").strip()
            duracao_raw = request.form.get("duracao", "").strip()
            ano_raw = request.form.get("ano_lancamento", "").strip()
            id_genero_raw = request.form.get("id_genero", "").strip()
            id_album_raw = request.form.get("id_album", "").strip()
            posicao_raw = request.form.get("posicao_album", "").strip()
            id_artista_raw = request.form.get("id_artista", "").strip()
            id_compositor_raw = request.form.get("id_compositor", "").strip()

            try:
                duracao = int(duracao_raw)
                ano_lancamento = int(ano_raw)
                id_genero = int(id_genero_raw)
                id_album = int(id_album_raw) if id_album_raw else None
                posicao_album = int(posicao_raw) if posicao_raw else None
                id_artista = int(id_artista_raw)
                id_compositor = int(id_compositor_raw)

                with conn.cursor() as cur:
                    cur.execute(
                        """
                        INSERT INTO musica (
                            nome_musica, duracao, ano_lancamento,
                            id_genero, id_album, posicao_album
                        )
                        VALUES (%s, %s, %s, %s, %s, %s)
                        RETURNING id_musica;
                        """,
                        (nome_musica, duracao, ano_lancamento, id_genero, id_album, posicao_album),
                    )
                    id_musica_gerado = cur.fetchone()[0]

                    cur.execute(
                        """
                        INSERT INTO musica_artista_posse (id_musica, id_artista)
                        VALUES (%s, %s);
                        """,
                        (id_musica_gerado, id_artista),
                    )

                    cur.execute(
                        """
                        INSERT INTO musica_artista_composicao (id_musica, id_artista)
                        VALUES (%s, %s);
                        """,
                        (id_musica_gerado, id_compositor),
                    )

                    novo_total = None
                    if id_album is not None:
                        cur.execute(
                            "SELECT numero_musicas FROM lancamento WHERE id_lancamento = %s;",
                            (id_album,),
                        )
                        row = cur.fetchone()
                        if row:
                            novo_total = row[0]

                conn.commit()
                msg = f"Música '{nome_musica}' cadastrada com ID {id_musica_gerado}."
                if novo_total is not None:
                    msg += f" O álbum {id_album} agora possui {novo_total} faixa(s) (gatilho RN03)."
                flash(msg, "sucesso")
                return redirect(url_for("inserir"))

            except (ValueError, psycopg2.Error) as err:
                conn.rollback()
                flash(f"Erro ao inserir no banco: {err}", "erro")

        generos, albuns, artistas = carregar_opcoes_formulario(conn)
        return render_template("inserir.html", generos=generos, albuns=albuns, artistas=artistas)
    finally:
        conn.close()


@app.route("/consultar", methods=["GET"])
def consultar():
    titulo = request.args.get("titulo", "").strip()
    artista = request.args.get("artista", "").strip()
    id_genero_raw = request.args.get("id_genero", "").strip()
    duracao_min_raw = request.args.get("duracao_min", "").strip()

    id_genero = int(id_genero_raw) if id_genero_raw.isdigit() else None
    duracao_min = int(duracao_min_raw) if duracao_min_raw.isdigit() else None

    conn = get_connection()
    try:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute("SELECT id_genero, nome_gen FROM genero_musical ORDER BY nome_gen;")
            generos = cur.fetchall()

            sql = """
                SELECT m.id_musica,
                       m.nome_musica,
                       m.duracao,
                       m.ano_lancamento,
                       gm.nome_gen AS genero,
                       COALESCE(l.nome_lancamento, 'Single / Avulsa') AS album,
                       m.posicao_album,
                       COALESCE(STRING_AGG(DISTINCT a.nome_artistico, ', '), '-') AS artistas
                FROM musica m
                INNER JOIN genero_musical gm ON gm.id_genero = m.id_genero
                LEFT JOIN lancamento l ON l.id_lancamento = m.id_album
                LEFT JOIN musica_artista_posse map ON map.id_musica = m.id_musica
                LEFT JOIN artista a ON a.id_artista = map.id_artista
                WHERE (%s = '' OR m.nome_musica ILIKE %s OR COALESCE(l.nome_lancamento, '') ILIKE %s)
                  AND (%s IS NULL OR m.id_genero = %s)
                  AND (%s IS NULL OR m.duracao >= %s)
                  AND (
                      %s = ''
                      OR EXISTS (
                          SELECT 1
                          FROM musica_artista_posse map2
                          INNER JOIN artista a2 ON a2.id_artista = map2.id_artista
                          WHERE map2.id_musica = m.id_musica
                            AND a2.nome_artistico ILIKE %s
                      )
                      OR EXISTS (
                          SELECT 1
                          FROM musica_artista_composicao mac
                          INNER JOIN artista ac ON ac.id_artista = mac.id_artista
                          WHERE mac.id_musica = m.id_musica
                            AND ac.nome_artistico ILIKE %s
                      )
                  )
                GROUP BY m.id_musica, m.nome_musica, m.duracao, m.ano_lancamento,
                         gm.nome_gen, l.nome_lancamento, m.posicao_album
                ORDER BY m.id_musica
                LIMIT 100;
            """
            padrao_titulo = f"%{titulo}%"
            padrao_artista = f"%{artista}%"
            params = (
                titulo, padrao_titulo, padrao_titulo,
                id_genero, id_genero,
                duracao_min, duracao_min,
                artista, padrao_artista, padrao_artista,
            )
            cur.execute(sql, params)
            resultados = cur.fetchall()

        return render_template(
            "consultar.html",
            generos=generos,
            resultados=resultados,
            filtros={
                "titulo": titulo,
                "artista": artista,
                "id_genero": id_genero_raw,
                "duracao_min": duracao_min_raw,
            },
        )
    finally:
        conn.close()


if __name__ == "__main__":
    app.run(debug=True, port=5000)