# Seção 4 — Consultas em Álgebra Relacional

Sistema de Gestão de Streaming de Músicas — DCC 060 (Banco de Dados)

## 4.1 Notação utilizada

A notação segue a apresentada em sala. Os nomes de relações e de atributos são os do modelo lógico (seção 3.2.1). As variáveis intermediárias usam PascalCase sem underscore (`MusicasSingle`), para se distinguirem dos atributos e das tabelas (`Nome_Musica`, `Playlist_Musica`).

| Símbolo | Significado |
|---|---|
| `Nome ← Expressão` | atribuição de nome a uma relação |
| `Nome(A1, A2) ← Expressão` | substituição de nomes de atributos |
| `σ cond (R)` | seleção |
| `π A1, A2 (R)` | projeção |
| `R ∪ S`, `R ∩ S`, `R − S` | união, intersecção e diferença (relações compatíveis em domínio; o resultado usa os nomes da relação da esquerda) |
| `R ⊗ S` | produto cartesiano |
| `¬U (R)` | complemento de R em relação ao universo U (com R ⊆ U): `U − R` |
| `R ∪\| S` | união exclusiva: `(R ∪ S) − (R ∩ S)` |
| `R ⋈[cond] S` | junção θ (ou equi-junção, quando todas as comparações são `=`) |
| `R ⋈ S` | junção natural (pelos atributos de mesmo nome) |
| `R ⟕[cond] S` | junção externa à esquerda: mantém todas as tuplas de R; os atributos de S ficam `NULL` quando não há correspondência |
| `R ÷ S` | divisão |

Convenções: `E` é a conjunção de condições; `Rel.Atrib` qualifica um atributo quando o nome existe em mais de uma relação; constantes de texto ficam entre aspas simples.

---

## 4.2 Consultas

### Consulta 1 — União

**Pergunta:** Quais são os nomes das músicas que pertencem a um single ou a um álbum?

**Operadores:** ∪, π, equi-junção, junção natural.

```
MusicasSingle ← π ID_Musica (Single)
MusicasAlbum  ← π ID_Musica (Musica ⋈[Musica.ID_Album = Album.ID_Album] Album)
MusicasUniao  ← MusicasSingle ∪ MusicasAlbum
Resultado     ← π Nome_Musica (MusicasUniao ⋈ Musica)
```

---

### Consulta 2 — Intersecção

**Pergunta:** Quais são os nomes das músicas que pertencem a um single e também a um álbum?

**Operadores:** ∩, π, equi-junção, junção natural.

```
MusicasSingle ← π ID_Musica (Single)
MusicasAlbum  ← π ID_Musica (Musica ⋈[Musica.ID_Album = Album.ID_Album] Album)
MusicasAmbos  ← MusicasSingle ∩ MusicasAlbum
Resultado     ← π Nome_Musica (MusicasAmbos ⋈ Musica)
```

---

### Consulta 3 — Produto cartesiano e seleção

**Pergunta:** Quais são os nomes artísticos dos artistas que lançaram singles?

**Operadores:** ⊗, σ, π.

```
Produto   ← Artista ⊗ Lancamento_Artista_Posse ⊗ Single
Filtrado  ← σ (Artista.ID_Artista = Lancamento_Artista_Posse.ID_Artista)
              E (Lancamento_Artista_Posse.ID_Lancamento = Single.ID_Single) (Produto)
Resultado ← π Nome_Artistico (Filtrado)
```

---

### Consulta 4 — Divisão

**Pergunta:** Quais são os nomes das playlists que contêm todas as músicas do álbum "Die Lit"?

**Operadores:** ÷, σ, π, equi-junção, junção natural.

```
MusicasDoAlbum ← π Musica.ID_Musica (
                     σ Nome_Lancamento = 'Die Lit' (
                         Musica ⋈[Musica.ID_Album = Lancamento.ID_Lancamento] Lancamento))
PlaylistMusica ← π ID_Playlist, ID_Musica (Playlist_Musica)
IDsPlaylists   ← PlaylistMusica ÷ MusicasDoAlbum
Resultado      ← π Nome_Playlist (IDsPlaylists ⋈ Playlist)
```

`Album.ID_Album` é chave estrangeira para `Lancamento.ID_Lancamento`; por isso a junção de `Musica` com `Lancamento` é feita direto por `Musica.ID_Album`, e é em `Lancamento` que está o nome do álbum. A projeção `π ID_Playlist, ID_Musica` descarta `Posicao`, de modo que o dividendo tem apenas os atributos que o divisor cobre.

---

### Consulta 5 — Seleção, projeção e junções

**Pergunta:** Quais são os nomes artísticos dos artistas que têm contrato com a gravadora "Sol Nascente Discos", acompanhados do nome da gravadora?

**Operadores:** σ, π, equi-junção, junção natural.

```
GravadoraAlvo ← σ Nome_Emp = 'Sol Nascente Discos' (Empresa_Musical)
ArtistasGrav  ← Artista ⋈ Gravadora
ContratoGrav  ← ArtistasGrav
                    ⋈[ArtistasGrav.ID_Gravadora = GravadoraAlvo.ID_Empresa]
                GravadoraAlvo
Resultado     ← π Nome_Artistico, Nome_Emp (ContratoGrav)
```

---

### Consulta 6 — Junção natural

**Pergunta:** Quais são os nomes artísticos dos artistas que são guitarristas em alguma banda?

**Operadores:** σ, π, junção natural.

```
Guitarristas ← σ Funcao = 'Guitarrista' (Artista_Grupo)
Resultado    ← π Nome_Artistico (Guitarristas ⋈ Artista)
```

---

### Consulta 7 — Seleção composta e equi-junção

**Pergunta:** Quais são os nomes artísticos dos artistas que fizeram algum lançamento (single ou álbum) nos anos 90?

**Operadores:** σ, π, equi-junção, junção natural.

```
Lancamentos90 ← σ Ano_Lancamento ≥ 1990 E Ano_Lancamento ≤ 1999 (Lancamento)
PosseDos90    ← Lancamento_Artista_Posse
                    ⋈[Lancamento_Artista_Posse.ID_Lancamento = Lancamentos90.ID_Lancamento]
                Lancamentos90
Resultado     ← π Nome_Artistico (PosseDos90 ⋈ Artista)
```

---

### Consulta 8 — Complemento

**Pergunta:** Quais são os nomes dos gêneros musicais que não têm nenhuma música cadastrada?

**Operadores:** ¬, π, junção natural.

```
Universo         ← π ID_Genero (Genero_Musical)
GenerosComMusica ← π ID_Genero (Musica)
GenerosSemMusica ← ¬Universo (GenerosComMusica)        (= Universo − GenerosComMusica)
Resultado        ← π Nome_Gen (GenerosSemMusica ⋈ Genero_Musical)
```

---

### Consulta 9 — Diferença

**Pergunta:** Quais são os nomes artísticos dos artistas que lançaram singles, mas nunca lançaram álbuns?

**Operadores:** −, π, equi-junção, junção natural.

```
ArtistasSingle ← π ID_Artista (
                     Lancamento_Artista_Posse
                         ⋈[Lancamento_Artista_Posse.ID_Lancamento = Single.ID_Single] Single)
ArtistasAlbum  ← π ID_Artista (
                     Lancamento_Artista_Posse
                         ⋈[Lancamento_Artista_Posse.ID_Lancamento = Album.ID_Album] Album)
SoSingle       ← ArtistasSingle − ArtistasAlbum
Resultado      ← π Nome_Artistico (SoSingle ⋈ Artista)
```

---

### Consulta 10 — Junção externa

**Pergunta:** Quais são os ouvintes e os nomes de suas playlists, incluindo os ouvintes que não têm nenhuma playlist?

**Operadores:** ⟕, π, junção natural.

```
PlaylistsOuvinte ← Playlist_Ouvinte ⋈ Playlist
Externa          ← Ouvinte ⟕[Ouvinte.ID_Ouvinte = PlaylistsOuvinte.ID_Ouvinte] PlaylistsOuvinte
Resultado        ← π Apelido, Nome_Playlist (Externa)
```

Os ouvintes sem playlist aparecem com `Nome_Playlist = NULL`. Na projeção final não há ambiguidade: `Apelido` só existe em `Ouvinte` e `Nome_Playlist` só existe em `PlaylistsOuvinte`.

Equivalência com os operadores básicos (a junção externa à esquerda é uma junção, mais os ouvintes sem par completados com `NULL`):

```
Interna ← Ouvinte ⋈[Ouvinte.ID_Ouvinte = PlaylistsOuvinte.ID_Ouvinte] PlaylistsOuvinte
SemPar  ← Ouvinte − π Ouvinte.* (Interna)
Nulos   ← { <NULL, ..., NULL> }
Externa ← Interna ∪ (SemPar ⊗ Nulos)
```

Para que a união seja compatível, as aridades precisam bater:

- `SemPar` tem **todos** os atributos de `Ouvinte` (a projeção `π Ouvinte.*` de `Interna` tem o mesmo esquema de `Ouvinte`, então a diferença é válida);
- `Nulos` é uma relação de uma única tupla, com **um `NULL` para cada atributo de `PlaylistsOuvinte`** (incluindo o seu `ID_Ouvinte`, que também aparece em `Interna`);
- assim, `SemPar ⊗ Nulos` tem os mesmos atributos de `Interna` (os de `Ouvinte` seguidos dos de `PlaylistsOuvinte`), e a união é compatível.

---

### Consulta 11 — União exclusiva

**Pergunta:** Quais são os nomes artísticos dos artistas que participam de músicas como convidados (feat) ou compõem músicas, mas não fazem as duas coisas?

**Operadores:** ∪|, π, junção natural.

```
Convidados   ← π ID_Artista (Musica_Artista_Participacao)
Compositores ← π ID_Artista (Musica_Artista_Composicao)
UmPapel      ← Convidados ∪| Compositores     (= (Convidados ∪ Compositores) − (Convidados ∩ Compositores))
Resultado    ← π Nome_Artistico (UmPapel ⋈ Artista)
```

---

### Consulta 12 — Junção θ e substituição de nomes de atributos

**Pergunta:** Quais são os pares de artistas (nomes artísticos) que pertencem à mesma banda?

**Operadores:** ⋈ θ (com `=` e `<`), substituição de nomes de atributos, π, junção natural.

```
A1(ID_Artista1, ID_Grupo1) ← π ID_Artista, ID_Grupo (Artista_Grupo)
A2(ID_Artista2, ID_Grupo2) ← π ID_Artista, ID_Grupo (Artista_Grupo)
Pares                      ← A1 ⋈[ID_Grupo1 = ID_Grupo2 E ID_Artista1 < ID_Artista2] A2
N1(ID_Artista1, Nome1)     ← π ID_Artista, Nome_Artistico (Artista)
N2(ID_Artista2, Nome2)     ← π ID_Artista, Nome_Artistico (Artista)
Resultado                  ← π Nome1, Nome2 ((Pares ⋈ N1) ⋈ N2)
```

A condição `ID_Artista1 < ID_Artista2` evita pares repetidos e o par de um artista com ele mesmo. A substituição de nomes é necessária porque a mesma relação, `Artista_Grupo`, entra duas vezes na junção.

---

## 4.3 Cobertura dos operadores

| Operador | Consultas |
|---|---|
| União (∪) | 1 |
| Intersecção (∩) | 2 |
| Diferença (−) | 9 |
| Produto cartesiano (⊗) | 3 |
| Complemento (¬) | 8 |
| União exclusiva (∪\|) | 11 |
| Seleção (σ) | 3, 4, 5, 6, 7 |
| Projeção (π) | 1 a 12 |
| Junção θ | 12 |
| Equi-junção | 1, 2, 4, 5, 7, 9 |
| Junção natural | 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12 |
| Junção externa (⟕) | 10 |
| Divisão (÷) | 4 |
| Atribuição de nome a relações (←) | 1 a 12 |
| Substituição de nomes de atributos | 12 |